# Checkout performance and recovery

The local benchmark exercises the Fastify checkout handler and its AMQP publisher over loopback. The most important result came from interrupting an acknowledgement. The first attempt returned HTTP 503 even though the receiver had the order. Retrying with the same key produced a second delivery. Makeline's replay check preserved one completed order in the in-memory repository.

## Results

Each run contains 600 measured checkouts. All 1,800 returned HTTP 201 with the expected 30-digit order ID and a total of $2,699.97 CAD. The two fault requests and their retries in each run are separate from the latency samples.

| Run | In flight | Requests/s | p50 ms | p95 ms | p99 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Pilot](../.ecc/benchmarks/pilot.json) | 1 | 128 | 6.920 | 11.655 | 26.114 |
| Pilot | 10 | 217 | 38.474 | 121.698 | 124.095 |
| [Baseline](../.ecc/benchmarks/checkout.json) | 1 | 175 | 5.554 | 7.054 | 8.258 |
| Baseline | 10 | 290 | 34.601 | 39.869 | 41.319 |
| [Repeat](../.ecc/benchmarks/repeat.json) | 1 | 161 | 6.179 | 7.388 | 10.487 |
| Repeat | 10 | 279 | 34.654 | 40.544 | 42.907 |

Each value is the median of three rounds at that concurrency. In the baseline, ten simultaneous clients completed more requests per second, while p95 rose from 7.054 to 39.869 ms. The repeat was close to the baseline. The pilot's three ten-client p95 values ranged from 48.386 to 229.780 ms. The cause of that variation is unknown. These short runs cannot establish a production latency target or sustainable AKS capacity.

## What was measured

- The [workload](checkout.cjs) runs on macOS x64 with Node 22.23.1, Fastify 5.12.10 and Rhea 3.0.5. It uses the Order Service application and plugins with request logging disabled. The client, application, HTTP catalogue fixture and AMQP receiver share one Node process. Each uses loopback sockets.
- Each checkout uses two PlayStation 5 units and one MacBook Air M4. The catalogue serves fixed prices. The publisher opens a connection for each order. The receiver checks the body, AMQP message ID and trace property before accepting. It has no durable queue.
- Warm-up sends 20 requests at each concurrency. Six rounds then use 1, 10, 10, 1, 1 and 10 clients. Each round sends 100 requests. Each client waits for the previous response before sending another. Every measured response body was 64 bytes.
- Timing starts before HTTP fetch and ends after reading the body. The raw files contain sorted microsecond samples. The 95th sample of 100 is the round p95. Throughput uses the elapsed time for the whole round. An unexpected response, missing delivery or wrong total fails the run.
- The path excludes browser rendering, real catalogue storage, broker persistence, database latency, fulfillment, analytics and cloud networking. The pilot preceded the handoff to the Go test. Both later runs included that separate verification.

## Recovery timeline

Elapsed times below start at the first attempt of each baseline drill. The harness clears the fault immediately after it checks the failure and retries once with the same idempotency key. These intervals include the two HTTP attempts. They do not measure automatic infrastructure recovery or an outage detection target.

| Event | Catalogue unavailable | AMQP acknowledgement lost |
| --- | ---: | ---: |
| Fault active, first attempt begins | 0 ms | 0 ms |
| Checkout returns 503 | 2.525 ms | 8.586 ms |
| Fixture restored | 2.529 ms | 8.589 ms |
| Retry returns 201 | 9.456 ms | 14.376 ms |
| Messages received across both attempts | 1 | 2 |

The catalogue fixture returns HTTP 503 before the publisher runs. In the second scenario the receiver closes its socket after reading the message and before acknowledging it. The [runner](run.py) passes the two matching bodies through a temporary file to Makeline's Go delivery test. The test separately simulates a failed database write, a failed consumer acknowledgement after persistence, and redelivery after completion. It checks one write, one successful acknowledgement and final status 2. This uses the real delivery handler with a test repository. The Go test runs after timing ends.

For a similar incident, check [delivery outcomes and reconnects](../monitoring/README.md). Confirm catalogue availability first. If broker confirmation is uncertain, keep the original checkout key and inspect the saved order before retrying. Confirm the queue drains and check for conflicting messages in quarantine. A replay must preserve the existing fulfillment status.

## Reproduce locally

Run from the platform root. The saved evidence check requires Python 3.9 or newer. For a new run, install the sibling Order Service dependencies with `npm ci` and provide Go 1.26+ with the Makeline modules available. Use Node 22 or 24. No Docker daemon or Azure login is needed.

```sh
python3 performance/run.py --show
make evidence
make performance-check
```

The live check expects `../CST8915-Final/bestbuy-order-service` and `../CST8915-Final/bestbuy-makeline-service`. With a different layout, use `python3 performance/run.py --services /path/to/service-repositories --save /tmp/checkout-run.json`. The output file must be new. The runner prints p95 changes relative to the baseline. Repeat under similar machine load and compare runtime versions and the order source fingerprint before interpreting changes.

The platform workflow checks [recorded sample arithmetic and recovery assertions](../tests/test_performance.py). Timing comparisons remain a local exercise because the service repositories are separate and shared runner load varies.
