'use strict'

// Run with the Order Service's own dependency tree. Only loopback targets are used.
const assert = require('node:assert/strict')
const { once } = require('node:events')
const { createServer } = require('node:http')
const { createRequire } = require('node:module')
const { resolve } = require('node:path')
const { performance } = require('node:perf_hooks')
const { createHash } = require('node:crypto')
const { readFileSync, writeFileSync } = require('node:fs')
const service = createRequire(resolve(process.argv[2] || '../CST8915-Final/bestbuy-order-service', 'package.json'))
const host = '127.0.0.1'
const items = [{ productId: 4, quantity: 2, price: 649.99 }, { productId: 1, quantity: 1, price: 1399.99 }]
const payload = JSON.stringify({ customerId: 'synthetic', items })
const catalogueBody = JSON.stringify(items.map(({ productId: id, price }) => ({ id, price })))
const micros = start => Math.round((performance.now() - start) * 1000)
const nextKey = (() => {
  let counter = 0
  return () => String(++counter).padStart(30, '0')
})()

function fingerprint() {
  const hash = createHash('sha256')
  for (const file of ['app.js', 'plugins/messagequeue.js', 'routes/root.js', 'telemetry.js', 'package-lock.json']) {
    hash.update(readFileSync(service.resolve('./' + file)))
  }
  return hash.digest('hex')
}

async function run() {
  const broker = service('rhea').create_container({ autoaccept: false })
  const app = service('fastify')({ logger: false })
  const delivered = new Map()
  let fault = null
  const catalogue = createServer((req, res) => {
    if (fault === 'catalogue-unavailable') return res.writeHead(503).end()
    res.writeHead(200, { 'content-type': 'application/json' }).end(catalogueBody)
  })
  broker.sasl_server_mechanisms.enable_plain((user, password) => user === 'fixture' && password === 'fixture')
  broker.on('message', ({ message, delivery, connection }) => {
    const order = JSON.parse(message.body.content.toString())
    assert.equal(order.orderId, message.message_id)
    assert.deepEqual(order.items, items)
    assert.match(message.application_properties.traceparent, /^00-[a-f0-9]{32}-[a-f0-9]{16}-01$/)
    const copies = delivered.get(order.orderId) || []
    copies.push(message.body.content.toString())
    delivered.set(order.orderId, copies)
    if (fault === 'lost-ack') connection.socket.destroy()
    else delivery.accept()
  })
  const receiver = broker.listen({ host, port: 0, autoaccept: false })
  try {
    await once(receiver, 'listening')
    catalogue.listen(0, host)
    await once(catalogue, 'listening')
    Object.assign(process.env, {
      PRODUCT_SERVICE_URL: 'http://' + host + ':' + catalogue.address().port + '/',
      ORDER_QUEUE_HOSTNAME: host, ORDER_QUEUE_PORT: String(receiver.address().port),
      ORDER_QUEUE_USERNAME: 'fixture', ORDER_QUEUE_PASSWORD: 'fixture',
      ORDER_QUEUE_NAME: 'orders', ORDER_QUEUE_RECONNECT_LIMIT: '0',
      ORDER_QUEUE_TRANSPORT: 'tcp', USE_WORKLOAD_IDENTITY_AUTH: 'false'
    })
    app.register(service('./app'))
    const url = await app.listen({ host, port: 0 })
    async function checkout(key, expectedStatus) {
      const start = performance.now()
      const res = await fetch(url + '/', {
        method: 'POST', body: payload, signal: AbortSignal.timeout(20000),
        headers: { 'Content-Type': 'application/json', 'Idempotency-Key': key }
      })
      const text = await res.text()
      const elapsed = micros(start)
      assert.equal(res.status, expectedStatus, text)
      const body = JSON.parse(text)
      if (expectedStatus === 201) {
        assert.equal(body.orderId, key)
        assert.equal(body.totalCents, 269997)
      } else {
        assert.equal(body.error, fault === 'lost-ack' ? 'Order queue did not confirm delivery' : 'Could not check prices')
      }
      return { elapsed, bytes: Buffer.byteLength(text), status: res.status }
    }

    async function batch(count, concurrency) {
      const samples = []
      const start = performance.now()
      await Promise.all(Array.from({ length: concurrency }, async () => {
        for (let i = 0; i < count / concurrency; i++) {
          const key = nextKey()
          const result = await checkout(key, 201)
          assert.equal(delivered.get(key)?.length, 1)
          samples.push(result)
        }
      }))
      const wallUs = micros(start)
      assert.equal(samples.length, count)
      assert.ok(samples.every(s => s.bytes === samples[0].bytes))
      const latencyUs = samples.map(s => s.elapsed).sort((a, b) => a - b)
      const at = p => latencyUs[Math.ceil(count * p / 100) - 1]
      return {
        concurrency, requests: count, status201: samples.filter(s => s.status === 201).length,
        bytesPerResponse: samples[0].bytes, wallUs, requestsPerSecond: Math.round(count * 1e6 / wallUs),
        p50Us: at(50), p95Us: at(95), p99Us: at(99), latencyUs
      }
    }

    async function recover(kind) {
      const key = nextKey()
      fault = kind
      const start = performance.now()
      const failed = await checkout(key, 503)
      const failureUs = micros(start)
      assert.equal(delivered.get(key)?.length || 0, kind === 'lost-ack' ? 1 : 0)
      fault = null
      const restoredUs = micros(start)
      const retry = await checkout(key, 201)
      const recoveredUs = micros(start)
      const copies = delivered.get(key)
      assert.equal(copies.length, kind === 'lost-ack' ? 2 : 1)
      assert.equal(new Set(copies).size, 1)
      if (kind === 'lost-ack' && process.env.RETAILOPS_REPLAY_FIXTURE) {
        writeFileSync(process.env.RETAILOPS_REPLAY_FIXTURE, JSON.stringify(copies), { flag: 'wx', mode: 0o600 })
      }
      return { kind, failureUs, restoredUs, recoveredUs, statuses: [failed.status, retry.status],
        deliveries: copies.length, distinctBodies: new Set(copies).size }
    }

    const startedAt = new Date().toISOString()
    await batch(20, 1)
    await batch(20, 10)
    const rounds = []
    for (const concurrency of [1, 10, 10, 1, 1, 10]) rounds.push(await batch(100, concurrency))
    const recovery = [await recover('catalogue-unavailable'), await recover('lost-ack')]
    return { startedAt, node: process.version, platform: process.platform, arch: process.arch,
      fastify: app.version, rhea: service('rhea/package.json').version, sourceHash: fingerprint(),
      warmupRequests: 40, totalCents: 269997, rounds, recovery }
  } finally {
    await app.close()
    catalogue.close()
    receiver.close()
  }
}

run().then(result => console.log(JSON.stringify(result, null, 2))).catch(error => {
  console.error(error)
  process.exitCode = 1
})
