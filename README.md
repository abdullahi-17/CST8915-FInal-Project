# RetailOps | Azure Kubernetes Platform

**Abdullahi Omer** · Cloud Development, Algonquin College

I deployed five services on Azure Kubernetes Service to follow an electronics order from checkout to a sales report. The engineering question was when the store could safely count a sale. A broker can accept a message before an employee sees the order, and a retry can deliver the same message twice.

[Presentation (PDF)](docs/portfolio/RetailOps.pdf) · [Demo walkthrough](docs/portfolio/README.md) · [Evidence](docs/evidence/README.md) · [Release audit](docs/roadmap.md)

**Deployment status** — The December 2026 Azure environment was retired after verification. The original manifests and service runs document that release. The later reliability, Helm, security and monitoring changes were tested locally.

## Follow order #39425

The [checkout](screenshots/checkout-39425.png) showed **$2,699.97 CAD before tax**. While the order was pending, Cosmos DB held no sales rows for it. After an employee fulfilled it, the analytics container held two rows totaling exactly 269,997 cents. The MacBook Air earned $100.01 more than the two PlayStation 5 consoles combined.

[![Local Store Admin report showing order 39425, three units and $2,699.97 CAD in fulfilled revenue](screenshots/report-39425.png)](docs/analytics.md#live-results-for-order-39425)

*Local Store Admin view of the [saved Azure records](analytics/order-39425.json). A separate [synthetic week](screenshots/report-sample-week.png) tests seven orders, a duplicate delivery and a day without sales.*

## Architecture

The original deployment used Terraform in Sweden Central. Customers reached Store Front through a load balancer. Employees reached Store Admin by port forwarding. Service Bus buffered orders, while Event Hubs carried fulfilled lines to the reporting pipeline.

```mermaid
flowchart TD
    Customer -->|Public HTTP| Front
    Employee -->|Port forward| Admin
    subgraph AKS["AKS · retailops namespace"]
        Front["Store Front"] --> Product["Product Service"]
        Front --> Order["Order Service"]
        Admin["Store Admin"] --> Product
        Admin -->|Fetch and fulfill| Make["Makeline"]
    end
    Order -->|Enqueue| SB["Service Bus · orders"]
    SB -->|Receive on fetch| Make
    Make <-->|Status and pending sales| DB["Cosmos DB · orders"]
    Make -->|Fulfilled items| EH["Event Hubs · order-events"]
    EH --> ASA["Stream Analytics"]
    ASA --> Sales["Cosmos DB · analytics"]
    Sales -->|Group by product| Manager["Cosmos DB query results"]
```

The diagram shows the recorded release. Fetching orders originally triggered queue collection. In the [updated workflow](docs/architecture/README.md#checkout-and-recovery), a background consumer saves each order before acknowledging it. Refreshing the admin page reads the database.

## Engineering results

| Question | Evidence and scope |
| --- | --- |
| Can one deployment identity change another service? | [AKS permission check](screenshots/deployment-rbac.png) allowed Store Front to patch itself and denied a patch to Order Service. [Static tests](tests/rbac_check.rb) check all five role bindings. |
| What happens if an acknowledgement is lost? | The [local recovery drill](performance/README.md) produced two deliveries and one write in the in-memory Go repository. Baseline p95 was 39.9 ms with ten clients on loopback. |
| How would I spot a backlog? | [Prometheus rule tests](monitoring/README.md) show the warning firing after two minutes above 20 ready messages and clearing when the simulated queue drains. |
| What prevents a release? | [Dependency scans](docs/evidence/security.md) found 20 critical occurrences before updates and zero afterward. Two high-severity advisories still affect both frontend builds. |
| What would continuous operation cost? | My [December estimate](docs/pricing.md) was $287.73 CAD per month at 10,000 orders. Stream Analytics accounted for 47%. This was a planning estimate before credits. |

[Infrastructure choices](docs/architecture/README.md) · [Engineering decisions](docs/decisions/README.md) · [Helm and rollback](docs/runbooks/helm.md) · [State recovery](docs/runbooks/terraform-state.md)

## Source code, images and deployment evidence

The original workflows published commit-tagged images and waited for each AKS rollout. The [manifests](Deployment%20Files/) preserve the image references. These runs predate the [local workflow changes](docs/runbooks/service-ci.md) that separate verification from manual publication.

| Component | Source | Docker Hub | Successful GitHub Actions run |
|---|---|---|---|
| Store Front | [Vue](https://github.com/abdullahi-17/bestbuy-store-front) | [Image tags](https://hub.docker.com/r/abdullahi17/bestbuy-store-front/tags) | [c3138c84](https://github.com/abdullahi-17/bestbuy-store-front/actions/runs/49065074388) |
| Store Admin | [Vue](https://github.com/abdullahi-17/bestbuy-store-admin) | [Image tags](https://hub.docker.com/r/abdullahi17/bestbuy-store-admin/tags) | [d2d105b8](https://github.com/abdullahi-17/bestbuy-store-admin/actions/runs/49065071420) |
| Product Service | [Rust](https://github.com/abdullahi-17/bestbuy-product-service) | [Image tags](https://hub.docker.com/r/abdullahi17/bestbuy-product-service/tags) | [cf080649](https://github.com/abdullahi-17/bestbuy-product-service/actions/runs/49065064542) |
| Order Service | [Node.js](https://github.com/abdullahi-17/bestbuy-order-service) | [Image tags](https://hub.docker.com/r/abdullahi17/bestbuy-order-service/tags) | [3f70f1e2](https://github.com/abdullahi-17/bestbuy-order-service/actions/runs/49065068817) |
| Makeline | [Go](https://github.com/abdullahi-17/bestbuy-makeline-service) | [Image tags](https://hub.docker.com/r/abdullahi17/bestbuy-makeline-service/tags) | [cc2f4659](https://github.com/abdullahi-17/bestbuy-makeline-service/actions/runs/49065066600) |

## Verify locally

With Python 3.9+, Toronto time zone data and Make, run these commands from the platform root. They use saved records and require no cloud credentials.

```sh
make evidence
python3 performance/run.py --show
```

The tests compare the order with its sales rows, recompute recorded latency percentiles and check the release references. The [verification guide](docs/runbooks/local-checks.md) covers Terraform, Helm and cross-service tests. See the [deployment record](docs/evidence/README.md) for screenshots and troubleshooting.

## Starter code and AI use

Abdullahi Omer · Algonquin College · CST8915 · Fall 2026

For the [CST8915 assignment](https://github.com/ramymohamed10/26F_Final_Project_Assignment), I reused these versions of the Algonquin Pet Store services from Lab 8.

- [store-front](https://github.com/abdullahi-17/store-front-L8/tree/236bc03b72435ee81022d992347d622ed1168e21)
- [store-admin](https://github.com/abdullahi-17/store-admin-L8/tree/f88c72ca630bebac4082f46032d3e46bba0fb934)
- [order-service](https://github.com/abdullahi-17/order-service-L8/tree/efab7128d19480e44877e3bed20945af2da6ec52)
- [product-service](https://github.com/abdullahi-17/product-service-L8/tree/92c12fc8e074ca0bbcdd5f60ad609515558392d1)
- [makeline-service](https://github.com/abdullahi-17/makeline-service-L8/tree/8c0d608ca4cb7a2496c62797841c74dadb9930e1)

I adapted the catalogue, storefront and employee dashboard for electronics. I wrote Terraform modules for the Azure resources, connected the services to Service Bus and Cosmos DB, and configured Kubernetes. I also set up a deployment pipeline for each service and built the worker that publishes sales events after fulfillment.

I used [OpenAI ChatGPT](https://chatgpt.com/) and [Codex](https://openai.com/codex/) for planning, interface design, code generation, troubleshooting, tests and documentation. I ran the initial deployment commands and checked the application behaviour in Azure. Codex also published the final code changes, verified the AKS rollouts and used Playwright to place and fulfill test order #39425. It queried Cosmos DB to compare the saved order with the sales records.

After the course, I used Codex to help organize the six repositories, implement and test reliability changes, analyze the saved deployment and prepare the portfolio materials.
