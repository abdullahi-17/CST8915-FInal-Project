# RetailOps | Best Buy store on Azure

**CST8915 · Fall 2026 · Abdullahi Omer**

A customer orders electronics through Store Front. An employee opens Store Admin to see pending orders and mark them fulfilled. The manager's question is **which products brought in the most revenue, and how many units did we sell?** I count fulfilled orders only. Revenue here means the value of the items before tax, shipping or returns.

I verified the retail workflow on AKS by placing an order, fulfilling it in Store Admin and checking that the order in Cosmos DB changed to status 2. The five deployment runs are linked below. The [analytics reconciliation guide](docs/analytics.md) separates the expected totals from the live evidence.

## Architecture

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
    Sales -->|Group by product| Manager["Manager report"]
```

When the employee refreshes the queue, Makeline receives orders from Service Bus and saves them in Cosmos DB. It also returns orders that were saved earlier and still need attention. Fulfillment sets the status and the analytics flag together. A worker checks for flagged orders every 15 seconds, publishes the line items and clears the flag after sending. A retry can deliver the same event again. The event ID stays the same for the same order, product and line position.

## Source code, images and deployment evidence

Each repository builds its own image on a push to main. The deployment files use the commit tags from the runs below. Each successful workflow replaces its deployment's image with a commit-tagged build and waits for the rollout.

| Component | Source | Docker Hub | Successful GitHub Actions run |
|---|---|---|---|
| Store Front | [Vue](https://github.com/abdullahi-17/bestbuy-store-front) | [Image tags](https://hub.docker.com/r/abdullahi17/bestbuy-store-front/tags) | [da0e6015](https://github.com/abdullahi-17/bestbuy-store-front/actions/runs/49056640740) |
| Store Admin | [Vue](https://github.com/abdullahi-17/bestbuy-store-admin) | [Image tags](https://hub.docker.com/r/abdullahi17/bestbuy-store-admin/tags) | [aa1a3e84](https://github.com/abdullahi-17/bestbuy-store-admin/actions/runs/49057244931) |
| Product Service | [Rust](https://github.com/abdullahi-17/bestbuy-product-service) | [Image tags](https://hub.docker.com/r/abdullahi17/bestbuy-product-service/tags) | [5ab6b542](https://github.com/abdullahi-17/bestbuy-product-service/actions/runs/49057216170) |
| Order Service | [Node.js](https://github.com/abdullahi-17/bestbuy-order-service) | [Image tags](https://hub.docker.com/r/abdullahi17/bestbuy-order-service/tags) | [266fff1f](https://github.com/abdullahi-17/bestbuy-order-service/actions/runs/49057225871) |
| Makeline | [Go](https://github.com/abdullahi-17/bestbuy-makeline-service) | [Image tags](https://hub.docker.com/r/abdullahi17/bestbuy-makeline-service/tags) | [7bcabffe](https://github.com/abdullahi-17/bestbuy-makeline-service/actions/runs/49059084837) |

## Why I chose these services

| Service | Decision and trade-off |
|---|---|
| AKS Free tier | Each service can roll out independently. One Linux worker fits my student quota, but if it goes offline all five services are affected. |
| Service Bus Basic | A queue lets checkout finish while an employee is offline. A queue alone cannot show an employee which orders were already received. |
| Cosmos DB for NoSQL, serverless | The order document keeps the items and status together. It works for uneven traffic. Using one store partition is convenient for this prototype but could concentrate requests as volume grows. |
| Event Hubs Basic | Fulfilled sales travel separately from pending orders. It adds another service to manage and the configured replay window is only one day. |
| Stream Analytics Standard V2 | SQL filters fulfilled lines and calculates revenue in cents. For 10,000 orders a month, a scheduled query could cost less if the manager accepts slower updates. |
| Standard Load Balancer | Customers can reach the storefront. Store Admin stays internal and requires a port forward. The demo uses HTTP and test data only. |
| Workload Identity | Order Service sends to the queue. Makeline receives, updates Cosmos DB and publishes sales. Each Azure permission is assigned separately. Recreating the identities requires updating the Kubernetes service account annotations. |

## Deployment

Use [the deployment guide](docs/deployment.md) with [Terraform](infrastructure/) and the [Kubernetes manifests](Deployment%20Files/). The [pricing worksheet](docs/pricing.md) uses Sweden Central, 10,000 orders per month and CAD before student credits.

## Troubleshooting

**Queue unavailable.** The health endpoint returned 200 while the fetch request timed out after ten seconds. Service Bus reported zero active and zero dead-lettered messages. I found that the receiver was waiting for another message before checking Cosmos DB. I added a five-second receive timeout. After that, the employee could see the pending order and fulfill it. A timeout alone does not prove the queue is empty, so I also checked the queue counters.

**Docker Hub upload.** My first storefront workflow logged in and built the image, then failed at the push step with insufficient token permissions. I replaced the publishing credential with a read/write token and kept the AKS image pull token read-only. The rerun pushed the image and verified the deployment.

## Starter code and AI use

I started with the [CST8915 assignment](https://github.com/ramymohamed10/26F_Final_Project_Assignment) and the Lab 8 Algonquin Pet Store services. The original versions are linked here.

- [store-front](https://github.com/abdullahi-17/store-front-L8/tree/236bc03b72435ee81022d992347d622ed1168e21)
- [store-admin](https://github.com/abdullahi-17/store-admin-L8/tree/f88c72ca630bebac4082f46032d3e46bba0fb934)
- [order-service](https://github.com/abdullahi-17/order-service-L8/tree/efab7128d19480e44877e3bed20945af2da6ec52)
- [product-service](https://github.com/abdullahi-17/product-service-L8/tree/92c12fc8e074ca0bbcdd5f60ad609515558392d1)
- [makeline-service](https://github.com/abdullahi-17/makeline-service-L8/tree/8c0d608ca4cb7a2496c62797841c74dadb9930e1)

I adapted the catalogue, customer interface and employee dashboard for electronics. My project work included Terraform modules, managed messaging and storage, Kubernetes configuration, individual deployment pipelines and the fulfilled-sales worker.

I used [OpenAI ChatGPT](https://chatgpt.com/) and [Codex](https://openai.com/codex/) for planning, interface design, code generation, troubleshooting, tests and documentation. I ran the deployment commands and checked the application behaviour in Azure.

## Monthly Cost Estimate

The estimated monthly infrastructure cost is **$287.73 CAD** for 10,000 orders, or approximately **$0.029 CAD per order**, before Azure student credits.

The estimate uses Sweden Central pricing and assumes continuous operation throughout the month.

[View the complete pricing breakdown, assumptions and calculations](docs/pricing.md)
