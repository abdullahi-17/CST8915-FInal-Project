# Platform boundaries

See the [system diagram](../../README.md#architecture) and [Kubernetes manifests](../../Deployment%20Files/).

| Workflow | Azure deployment | Local development |
| --- | --- | --- |
| Catalogue | Rust service on AKS, seeded in memory | Rust on port 3002 with a single-writer JSON snapshot |
| Checkout | Vue storefront and Fastify sender with Service Bus | Store Front on 8080, Order Service on 3000, catalogue price checks and RabbitMQ |
| Fulfillment | Internal admin, Go Makeline and Cosmos DB | Store Admin on 8081, Makeline on 3001 and MongoDB |
| Reporting | Event Hubs, Stream Analytics and a grouped Cosmos DB query | Replay the saved results with `make evidence` |

The Cosmos DB worker publishes fulfillment events. The MongoDB development path does not run that worker. Store Admin reads [two offline reports](../analytics.md#store-admin-reports). One uses the saved query results for a single order. The other uses synthetic orders. Live updates would require a reporting API.

The deployment used a public HTTP storefront for test data and port forwarding for Store Admin. Keep administrative routes private until application-level permissions are enforced.

## Why I chose these services

| Service | Decision and trade-off |
|---|---|
| AKS Free tier | Each service can roll out independently. One Linux worker fits my student quota, but if it goes offline all five services are affected. |
| Service Bus Basic | Customers can finish checkout even when no employee is online. Once an order leaves the queue, Store Admin needs Cosmos DB to keep track of it until fulfillment. |
| Cosmos DB for NoSQL, serverless | I keep the items and status in one order document. Serverless billing suits uneven traffic. Using one partition for the store keeps the prototype simple, but a busy store could send too many requests to that partition. |
| Event Hubs Basic | I used a separate stream for fulfilled sales so analytics can read events independently of the order queue. I have another service to manage and only one day to replay events. |
| Stream Analytics Standard V2 | SQL filters fulfilled lines and calculates revenue in cents. For 10,000 orders a month, a scheduled query could cost less if the manager accepts slower updates. |
| Standard Load Balancer | Customers can reach the storefront. Store Admin stays internal and requires a port forward. The demo uses HTTP and test data only. |
| Workload Identity | I assigned Azure permissions separately. Order Service sends messages to the queue. Makeline receives them, updates Cosmos DB and publishes sales events. If I recreate the identities, I need to update the Kubernetes service account annotations. |

## Checkout and recovery

This sequence describes the updated application code. The [local benchmark](../../performance/README.md) replaces the catalogue and broker with loopback fixtures and passes two captured deliveries into a Go test repository. It exercises the lost acknowledgement branch.

```mermaid
sequenceDiagram
    participant F as Store Front
    participant O as Order Service
    participant P as Product Service
    participant Q as Broker
    participant M as Makeline
    participant D as Order database
    F->>O: Checkout with stable key
    O->>P: Read catalogue prices
    P-->>O: Product IDs and prices
    O->>Q: Validated order and trace context
    alt Broker confirms
        Q-->>O: Accepted
        O-->>F: HTTP 201 with order ID and subtotal
    else Confirmation lost
        O-->>F: HTTP 503
        F->>O: Retry unchanged checkout with same key
        O->>P: Recheck prices
        P-->>O: Unchanged prices
        O->>Q: Republish with same order ID
        Q-->>O: Accepted
        O-->>F: HTTP 201
    end
    loop Each delivery independently
        Q->>M: Deliver order
        M->>D: Insert by ID or compare existing items and customer
        alt Stored or matching replay
            M->>Q: Acknowledge delivery
        else Conflicting content
            M->>Q: Quarantine
        else Storage unavailable
            Note over M,Q: Leave unsettled for redelivery
        end
    end
```

Confirmation and consumption can overlap. The retry key identifies one purchase. Each HTTP attempt gets a new trace ID for troubleshooting. A consumer span links to the publishing attempt through the broker's application properties.

## Delivery boundaries

```mermaid
flowchart LR
    PR["Service pull request or push to main"] --> CI["Reusable verification workflow"]
    Manual["Manual request on main"] --> Gate{"Confirmed and deployment enabled?"}
    Gate -->|No| Stop["Skip release"]
    Gate -->|Yes| CI
    CI --> Checks["Scan source, test, build and scan image"]
    Checks -->|Verification only| Done["No publication"]
    Checks -->|Successful manual release| Build["Rebuild and scan release image"]
    Build --> Push["Docker Hub"]
    Push --> Roll["Update one named AKS Deployment"]
```

This is the local workflow design. The platform repository separately checks Terraform, Helm, reporting and monitoring. The service workflow still uses `kubectl set image`. Keep that path and the [Helm drill](../runbooks/helm.md) in separate namespaces to avoid competing updates. Neither workflow provisions Azure.
