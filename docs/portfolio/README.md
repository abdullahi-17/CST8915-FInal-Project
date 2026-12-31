# RetailOps demonstration

Use the [seven-slide presentation](RetailOps.pdf) for a seven-minute walkthrough. The [editable HTML](index.html) also opens locally with the repository's screenshots. Print in landscape with backgrounds enabled and browser headers off to export another copy. Keep Azure offline.

## Opening

“I wanted to know when a retail order can safely become revenue. I deployed five services on AKS, followed a real test order through fulfillment and checked the result against Cosmos DB. Then I tested what happens when the customer gets an error even though the order reached the queue.”

## Walkthrough

| Time | Show | Explain |
| --- | --- | --- |
| 0:00–0:40 | Slide 1 · [Checkout](../../screenshots/checkout-39425.png) | Two consoles and one laptop. Use the pre-tax subtotal for the revenue check. The Azure deployment was retired after verification. |
| 0:40–1:40 | Slide 2 · [Architecture](../../README.md#architecture) | Terraform defines the resources. Service Bus holds work until a consumer takes it. Event Hubs carries fulfilled sales to Stream Analytics. |
| 1:40–2:40 | Slide 3 · [Pending](../../screenshots/order-pending-39425.png), [complete](../../screenshots/order-complete-39425.png), [saved records](../../analytics/order-39425.json) | Status changed from 0 to 2. The two lines add to 129,998 + 139,999 = 269,997 cents. The laptop earned more revenue, while the console sold more units. |
| 2:40–3:30 | Slide 4 · [Permission check](../../screenshots/deployment-rbac.png) | The Store Front release identity could patch its Deployment. It could not patch Order Service. Explain the difference between a deployment account and a workload identity. |
| 3:30–5:00 | Slide 5 · [Recovery timeline](../../performance/README.md#recovery-timeline) | The first response was 503. Retrying with the same key gave 201 and two identical deliveries. Makeline kept one completed order in a test repository. The measured timings cover local fixtures. |
| 5:00–5:50 | Slide 6 · [Cost worksheet](../pricing.md) | At 10,000 monthly orders, continuous streaming accounts for $136.29 of the $287.73 CAD estimate. Ask whether the manager needs immediate results or can wait for a scheduled report. |
| 5:50–7:00 | Slide 7 · [Synthetic week](../../screenshots/report-sample-week.png) and [release audit](../roadmap.md) | The sample includes one replay and a zero-sales day. The original Azure test established one order. Close with the remaining security and operational checks. |

## Terminal demonstration

Run these commands from the platform root with Make and Python 3.9+ installed. The saved checks need Toronto time zone data. They do not place orders or contact Azure.

```sh
make evidence
python3 performance/run.py --show
```

Expect the evidence tests to pass and the saved baseline to show two 503-to-201 recoveries, one consumer write and final status 2. To run a new drill with the service repositories installed, follow the [benchmark setup](../../performance/README.md#reproduce-locally). A new run will have different latencies.

## Questions to prepare for

**Does 201 guarantee the order is in Cosmos DB?** It confirms broker acceptance. Makeline stores the order separately. In the updated code it acknowledges the broker only after storage succeeds or a previous record matches.

**What would a health endpoint miss?** A process can respond while its consumer is disconnected. Check the ready-message count, reconnects and failed writes together. The [alert test](../../monitoring/README.md#respond-to-an-alert) exercises a simulated queue.

**What did you own?** Explain the starter services, your Terraform and application changes, deployment workflow and the [AI assistance disclosure](../../README.md#starter-code-and-ai-use). Keep the historical AKS run links separate from the subsequent local improvements.
