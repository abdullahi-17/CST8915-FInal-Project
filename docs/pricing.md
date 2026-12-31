# Azure cost estimate

I estimate that RetailOps would cost **$287.73 CAD** a month at 10,000 orders. I used that volume for pricing only.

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

## Monthly cost breakdown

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

## Cost per order

$287.73 / 10,000 orders = approximately **$0.029 CAD per order**.

## Pricing calculations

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

## How the design affects the cost

Stream Analytics is the largest expense at $136.29 CAD a month, about 47% of the total. I chose it so the store can process sales as employees fulfill orders.

At 10,000 orders a month, scheduled database queries could cost less if the manager can wait between updates.

I kept AKS costs down by using the free control plane and one worker node. If that node goes offline, all five services go down with it.

I chose Cosmos DB serverless because I expect relatively few transactions. The store pays for the request units it uses without reserving throughput around the clock.

I budgeted for continuous operation. The actual bill will vary with resource usage, traffic, storage and Azure rates.

## Pricing sources

I reviewed prices on December 12, 2026. I used the Azure Retail Prices API for most rates in Sweden Central, with CAD as the currency.

For the Load Balancer, I converted published USD rates to CAD at an estimated 1.43 CAD per USD.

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

## Why Terraform shows three streaming units

The [Terraform input](../infrastructure/main.tf) sets `streaming_units = 3` on the [Standard V2 job](../infrastructure/modules/analytics/main.tf). The [AzureRM resource reference](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/stream_analytics_job.html) points to the V2 conversion. [Microsoft’s streaming unit guide](https://learn.microsoft.com/en-us/azure/stream-analytics/stream-analytics-streaming-unit-consumption) maps the API value 3 to one-third of a V2 unit in the portal. The worksheet uses that fraction for 730 hours.
