# Deployment evidence

| Question | Record | Scope |
| --- | --- | --- |
| What ran on AKS? | [Pods and services](../../screenshots/aks-pods.png) and [release links](../../README.md#source-code-images-and-deployment-evidence) | Five recorded service releases |
| Who could change workloads? | [RBAC check](../../screenshots/deployment-rbac.png) | One allowed and one denied deployment action |
| Did fulfillment produce the correct sales? | [Reconciliation](../analytics.md) and [saved data](../../analytics/order-39425.json) | One controlled order, three units, two sales records |
| What would continuous operation cost? | [Pricing worksheet](../pricing.md) | December 2026 estimate for 10,000 orders per month |

Run `make evidence` from the platform root. It reads files locally. It does not contact Azure, verify current endpoint availability or rerun GitHub Actions.

## Local engineering evidence

| Claim | Reproduce or inspect | Limit |
| --- | --- | --- |
| A repeated checkout preserves a completed order | [AMQP recovery drill](../../performance/README.md) · `make performance-check` | Loopback receiver and Go in-memory repository |
| A backlog triggers and clears a warning | [Rule scenarios](../../monitoring/alerts.test.yml) · `make monitoring-check` | Synthetic time series |
| An order can be traced across services | [Recorded trace](../../monitoring/README.md#recorded-local-trace) · `make trace-check` | Temporary file handoff |
| Report totals agree across breakdowns | [Store Admin reports](../analytics.md#store-admin-reports) · `make reports-check` | One saved order and one synthetic week |
| Security scans identified fewer critical findings | [Comparison](security.md) | Dependency files only, including development packages |
| Infrastructure and workload settings are testable | [Local checks](../runbooks/local-checks.md) · `make check` | Mocked Terraform plans and rendered Helm resources |

## Test results from December 12, 2026

| Screenshot | What I checked |
|---|---|
| [AKS pods and services](../../screenshots/aks-pods.png) | All five pods reached `1/1 Running` with zero restarts. Store Front used a public load balancer and Store Admin used a ClusterIP. |
| [Store Front](../../screenshots/store-front.png) | The public address opened the electronics catalogue with 12 products. |
| [Store Admin](../../screenshots/pending-order.png) | Order #54949 was pending with two items worth $899.98 CAD. |
| [Service Bus queue](../../screenshots/service-bus.png) | In a separate local API test, the first request returned HTTP 503. A retry returned HTTP 201, and the `orders` queue showed one active message and zero dead letters. |
| [GitHub Actions permissions](../../screenshots/deployment-rbac.png) | Kubernetes allowed the `github-store-front` account to patch `store-front` and denied it permission to patch `order-service`. |

## Troubleshooting

When I tried to fetch pending orders, the request timed out after ten seconds even though the health endpoint returned HTTP 200. I checked the Service Bus counters because a timeout alone could not tell me whether the queue was empty. There were zero active messages and zero dead-lettered messages. Makeline was waiting for another message before checking Cosmos DB. I set a five-second limit on that wait. After the change, the employee could see and fulfill the saved order.

The first Store Front workflow signed in to Docker Hub and built the image, but the token lacked permission to push it. I gave the workflow a read/write token and kept the AKS pull token read-only. When I ran the workflow again, it pushed the image and verified the deployment.
