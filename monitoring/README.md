# RetailOps order monitoring

The local profile answers three questions. Did checkout receive broker confirmation? Did Makeline save and acknowledge the delivery? Are new orders waiting for a consumer? These signals track delivery attempts. Use the [sales records](../docs/analytics.md) to count fulfilled orders and revenue.

## Reproduce the checks

From the platform root, run `make monitoring-check` with Python 3 and promtool on PATH. The platform verification workflow uses Prometheus 3.17.0. This check validates [scrape targets](prometheus.yml), runs [alert scenarios](alerts.test.yml) and passes the nine dashboard queries through Prometheus's expression parser. It needs no running services.

Run `make trace-check` with Node, Go and the [service dependencies](../docs/runbooks/local-checks.md) installed. The default layout expects the two sibling repositories under `../CST8915-Final/`. For another location use `python3 monitoring/trace-check.py /path/to/service-repositories`.

The Node test sends a synthetic checkout through the Fastify route with a stub catalogue. A temporary file carries the exact message body and trace property to the Go delivery handler. The Go test checks that the database callback saved one order, the broker callback accepted it and the logged consumer span references the checkout span. The fixture is removed on exit. This tests the application handoff without a live transport.

### Recorded local trace

| Event | Trace ID | Span ID | Parent span |
| --- | --- | --- | --- |
| Checkout accepted | `5ec95a9fe58ce90cc95bdb0032f450bb` | `42277a89b0eb7435` | Root |
| Delivery accepted | `5ec95a9fe58ce90cc95bdb0032f450bb` | `cda3f2b34f535c88` | `42277a89b0eb7435` |

Each run generates new IDs. In a running service, copy the checkout response's `X-Trace-Id` and filter the two JSON logs by `trace_id`. The broker application property `traceparent` carries the link. An invalid or absent property starts an independent trace. A retry of the same order gets a new checkout trace. A broker redelivery gets a new consumer span. The logs contain the outcome and duration. The metric labels exclude customer, order and trace IDs.

## Run the dashboard locally

Start the updated services on the host with the [local setup](../docs/runbooks/local-checks.md). Use the Makeline repository's RabbitMQ Compose service with the Prometheus plugin enabled. Run only one broker. Prometheus and Grafana must be able to reach the host's loopback addresses.

| Target | URL | What to inspect |
| --- | --- | --- |
| Order Service | `http://127.0.0.1:9100/metrics` | Accepted, rejected and unavailable checkouts, accumulated duration |
| Makeline | `http://127.0.0.1:9101/metrics` | Delivery outcomes and consumer reconnects |
| RabbitMQ | `http://127.0.0.1:15692/metrics/per-object` | Ready messages for queue `orders` on virtual host `/` |

The [RabbitMQ per-object endpoint](https://www.rabbitmq.com/docs/prometheus) reports individual queues. The configuration keeps only the ready count for the local orders queue. The two service metrics listeners bind to loopback, separate from the storefront proxy. A port conflict can leave the business API running without telemetry.

From the platform root, start a local Prometheus process with a temporary data directory.

```sh
prometheus --config.file=monitoring/prometheus.yml \
  --storage.tsdb.path="$(mktemp -d)" --web.listen-address=127.0.0.1:9090
```

1. Open `http://127.0.0.1:9090/targets` and confirm all three targets are up.
2. Add a Grafana Prometheus data source with URL `http://127.0.0.1:9090`. Import [orders.json](orders.json) and select that data source.
3. Place a disposable order. Compare checkout attempts, delivery attempts and waiting messages. The five-minute mean duration panel shows no samples when no checkout occurred. Rate queries need at least two scrapes.
4. Inspect `http://127.0.0.1:9090/alerts` for rule state. This profile does not send notifications.

## Respond to an alert

| Alert | Trigger | First check |
| --- | --- | --- |
| RetailOpsOrderBacklog | More than 20 ready orders for two continuous minutes | Compare accepted checkouts and deliveries. Check consumer reconnects and database write failures. |
| RetailOpsScrapeDown | A target fails scrapes for one minute | Check listener ports and service logs. A failed scrape alone does not prove the API is down. |
| RetailOpsQueueMetricMissing | RabbitMQ is reachable but the orders series is missing for two minutes | Confirm the queue, virtual host and plugin configuration before treating the queue as empty. |
| RetailOpsDeliveryFailures | Estimated increase of at least three failed writes, acknowledgements or quarantine operations over five minutes | Separate storage failures from broker failures. Check for replay before reprocessing a message. |

The thresholds are starting values for a local demonstration. A backlog describes the number waiting, not the age of each message. In the rule test the count starts at 20, exceeds 20 at 15 seconds, fires at 2 minutes 15 seconds and clears at 2 minutes 30 seconds. A short spike and messages in `orders.dead` do not trigger this alert. Confirm the backlog returns to normal and failures stop increasing before closing an incident. Never purge the queue to clear an alert.

The December Azure release predates this profile. Real RabbitMQ and Service Bus property propagation, Grafana rendering, notification delivery and Azure monitoring remain unverified. The local RabbitMQ rule does not monitor Azure Service Bus.
