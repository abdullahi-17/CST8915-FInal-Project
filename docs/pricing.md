# Azure Cost Estimate

The estimated monthly cost of running RetailOps is **$287.73 CAD** based on 10,000 customer orders per month.

## Assumptions

- Region: Sweden Central
- Currency: Canadian dollars (CAD)
- Monthly orders: 10,000
- Average products per order: 2
- Monthly operating hours: 730
- One AKS worker node
- 10 GB of load balancer traffic
- 1 GB of Cosmos DB storage
- 3 million Cosmos DB request units
- Estimated exchange rate of 1 USD = 1.43 CAD for Load Balancer pricing
- Pay-as-you-go pricing before student credits and taxes

## Monthly Cost Breakdown

| Azure Service | Configuration | Monthly Cost (CAD) |
|---|---|---:|
| AKS | Free control plane | $0.00 |
| Virtual Machine | Standard_B2as_v2 | $81.32 |
| Managed Disk | Premium SSD P6, 64 GB | $16.07 |
| Load Balancer | Standard, first five rules and 10 GB | $26.17 |
| Public IP Addresses | Two Standard IPv4 addresses | $10.51 |
| Service Bus | Basic, 40,000 operations | <$0.01 |
| Cosmos DB | Serverless, 3 million RU and 1 GB | $1.67 |
| Event Hubs | Basic, one throughput unit and 20,000 events | $15.70 |
| Stream Analytics | Standard V2, 1/3 streaming unit | $136.29 |
| **Total** | | **$287.73** |

## Cost Per Order

$287.73 / 10,000 orders = approximately **$0.029 CAD per order**.

## Pricing Calculations

| Resource | Calculation |
|---|---|
| Worker node | 730 × $0.1114 |
| Managed disk | 1 × $16.0717 |
| Load Balancer | ((730 × $0.025) + (10 × $0.005)) × 1.43 |
| Public IPs | 2 × 730 × $0.0072 |
| Service Bus | 0.04 × $0.0716 |
| Cosmos DB | (3 × $0.4366) + $0.3579 |
| Event Hubs | (730 × $0.0215) + (0.02 × $0.0401) |
| Stream Analytics | 730 × $0.5601 / 3 |

## Design and Cost Considerations

Stream Analytics represents approximately 47% of the estimated monthly cost. I chose it because it allows sales data to be processed as employees fulfill orders.

For a smaller store processing 10,000 orders per month, scheduled database queries could reduce costs if the manager does not require real-time reporting.

I selected the free AKS control plane and a single worker node to reduce infrastructure costs. The main trade-off is availability. If the worker node becomes unavailable, all five application services are affected.

Cosmos DB serverless was selected because the application has relatively low transaction volumes and does not require continuously provisioned database throughput.

The estimate assumes continuous operation throughout the month. Actual costs depend on resource usage, traffic, storage and Azure pricing changes.

## Pricing Sources

Pricing reviewed December 12, 2026.

Most rates were retrieved through the Azure Retail Prices API using the Sweden Central region and CAD currency. Load Balancer pricing was estimated separately using published USD rates.

- [Azure Retail Prices API](https://learn.microsoft.com/en-us/rest/api/cost-management/retail-prices/azure-retail-prices)
- [Azure Kubernetes Service](https://azure.microsoft.com/en-ca/pricing/details/kubernetes-service/)
- [Azure Virtual Machines](https://azure.microsoft.com/en-ca/pricing/details/virtual-machines/linux/)
- [Azure Managed Disks](https://azure.microsoft.com/en-ca/pricing/details/managed-disks/)
- [Azure Load Balancer](https://azure.microsoft.com/en-ca/pricing/details/load-balancer/)
- [Load Balancer USD Rates](https://comparecloudservices.com/providers/microsoft-azure/services/azure-load-balancer)
- [Azure IP Addresses](https://azure.microsoft.com/en-ca/pricing/details/ip-addresses/)
- [Azure Service Bus](https://azure.microsoft.com/en-ca/pricing/details/service-bus/)
- [Azure Cosmos DB](https://azure.microsoft.com/en-ca/pricing/details/cosmos-db/)
- [Azure Event Hubs](https://azure.microsoft.com/en-ca/pricing/details/event-hubs/)
- [Azure Stream Analytics](https://azure.microsoft.com/en-ca/pricing/details/stream-analytics/)
- [Stream Analytics Unit Conversion](https://learn.microsoft.com/en-us/azure/stream-analytics/stream-analytics-streaming-unit-consumption)
