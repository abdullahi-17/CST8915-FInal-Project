# RetailOps | Best Buy store on Azure

**CST8915 · Fall 2026 · Abdullahi Omer**

I built RetailOps so customers can order electronics through Store Front and employees can review and fulfill orders in Store Admin. The store manager needs to know which products brought in the most revenue and how many units of each product sold.

I count a sale when an employee fulfills the order. Revenue is the total value of the items before tax, shipping or adjustments for returns.

I tested the ordering process on Azure Kubernetes Service (AKS). After I placed an order and fulfilled it in Store Admin, I checked that its status changed to 2 in Cosmos DB. In the [live test for order #39425](docs/analytics.md#live-results-for-order-39425), the MacBook Air M4 earned the most revenue at $1,399.99 CAD. The PlayStation 5 sold more units, with two consoles bringing in $1,299.98 CAD. The two sales records matched the $2,699.97 CAD checkout total.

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

When an employee refreshes Store Admin, Makeline reads new orders from Service Bus and saves them in Cosmos DB. It also retrieves any orders that are still pending, so the employee can find them even after they leave the queue.

When the employee fulfills an order, Makeline updates its status and flags it for analytics in the same operation. Every 15 seconds, a worker checks for flagged orders. It sends one event per line item to Event Hubs, then clears the flag. A retry can send the same event twice. Both copies have the same ID because Makeline uses the order, product and line position to identify each event.

## Source code, images and deployment evidence

A push to main starts the GitHub Actions workflow for that service. It builds a Docker image, tags it with the commit hash and pushes it to Docker Hub. The workflow then updates the corresponding AKS deployment and waits for the rollout to finish. The Kubernetes manifests use the image tags from these runs.

| Component | Source | Docker Hub | Successful GitHub Actions run |
|---|---|---|---|
| Store Front | [Vue](https://github.com/abdullahi-17/bestbuy-store-front) | [Image tags](https://hub.docker.com/r/abdullahi17/bestbuy-store-front/tags) | [c3138c84](https://github.com/abdullahi-17/bestbuy-store-front/actions/runs/49065074388) |
| Store Admin | [Vue](https://github.com/abdullahi-17/bestbuy-store-admin) | [Image tags](https://hub.docker.com/r/abdullahi17/bestbuy-store-admin/tags) | [d2d105b8](https://github.com/abdullahi-17/bestbuy-store-admin/actions/runs/49065071420) |
| Product Service | [Rust](https://github.com/abdullahi-17/bestbuy-product-service) | [Image tags](https://hub.docker.com/r/abdullahi17/bestbuy-product-service/tags) | [cf080649](https://github.com/abdullahi-17/bestbuy-product-service/actions/runs/49065064542) |
| Order Service | [Node.js](https://github.com/abdullahi-17/bestbuy-order-service) | [Image tags](https://hub.docker.com/r/abdullahi17/bestbuy-order-service/tags) | [3f70f1e2](https://github.com/abdullahi-17/bestbuy-order-service/actions/runs/49065068817) |
| Makeline | [Go](https://github.com/abdullahi-17/bestbuy-makeline-service) | [Image tags](https://hub.docker.com/r/abdullahi17/bestbuy-makeline-service/tags) | [cc2f4659](https://github.com/abdullahi-17/bestbuy-makeline-service/actions/runs/49065066600) |

### Test results from December 12, 2026

| Screenshot | What I checked |
|---|---|
| [AKS pods and services](screenshots/aks-pods.png) | All five pods reached `1/1 Running` with zero restarts. Store Front used a public load balancer and Store Admin used a ClusterIP. |
| [Store Front](screenshots/store-front.png) | The public address opened the electronics catalogue with 12 products. |
| [Store Admin](screenshots/pending-order.png) | Order #54949 was pending with two items worth $899.98 CAD. |
| [Service Bus queue](screenshots/service-bus.png) | In a separate local API test, the first request returned HTTP 503. A retry returned HTTP 201, and the `orders` queue showed one active message and zero dead letters. |
| [GitHub Actions permissions](screenshots/deployment-rbac.png) | Kubernetes allowed the `github-store-front` account to patch `store-front` and denied it permission to patch `order-service`. |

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

## Deployment

Follow [the deployment guide](docs/deployment.md) to provision Azure resources with [Terraform](infrastructure/) and apply the [Kubernetes manifests](Deployment%20Files/).

## Troubleshooting

When I tried to fetch pending orders, the request timed out after ten seconds even though the health endpoint returned HTTP 200. I checked the Service Bus counters because a timeout alone could not tell me whether the queue was empty. There were zero active messages and zero dead-lettered messages. Makeline was waiting for another message before checking Cosmos DB. I set a five-second limit on that wait. After the change, the employee could see and fulfill the saved order.

The first Store Front workflow signed in to Docker Hub and built the image, but the token lacked permission to push it. I gave the workflow a read/write token and kept the AKS pull token read-only. When I ran the workflow again, it pushed the image and verified the deployment.

## Starter code and AI use

For the [CST8915 assignment](https://github.com/ramymohamed10/26F_Final_Project_Assignment), I reused these versions of the Algonquin Pet Store services from Lab 8.

- [store-front](https://github.com/abdullahi-17/store-front-L8/tree/236bc03b72435ee81022d992347d622ed1168e21)
- [store-admin](https://github.com/abdullahi-17/store-admin-L8/tree/f88c72ca630bebac4082f46032d3e46bba0fb934)
- [order-service](https://github.com/abdullahi-17/order-service-L8/tree/efab7128d19480e44877e3bed20945af2da6ec52)
- [product-service](https://github.com/abdullahi-17/product-service-L8/tree/92c12fc8e074ca0bbcdd5f60ad609515558392d1)
- [makeline-service](https://github.com/abdullahi-17/makeline-service-L8/tree/8c0d608ca4cb7a2496c62797841c74dadb9930e1)

I adapted the catalogue, storefront and employee dashboard for electronics. I wrote Terraform modules for the Azure resources, connected the services to Service Bus and Cosmos DB, and configured Kubernetes. I also set up a deployment pipeline for each service and built the worker that publishes sales events after fulfillment.

I used [OpenAI ChatGPT](https://chatgpt.com/) and [Codex](https://openai.com/codex/) for planning, interface design, code generation, troubleshooting, tests and documentation. I ran the initial deployment commands and checked the application behaviour in Azure. Codex also published the final code changes, verified the AKS rollouts and used Playwright to place and fulfill test order #39425. It queried Cosmos DB to compare the saved order with the sales records.

## Monthly cost estimate

I estimate that running RetailOps continuously in Sweden Central for 10,000 orders a month would cost **$287.73 CAD** before student credits. That works out to about **$0.029 CAD per order**.

Stream Analytics accounts for about 47% of that estimate. The [pricing worksheet](docs/pricing.md) explains the usage assumptions and the cost of each service.
