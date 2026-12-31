# How to check the sales figures

For each item in a fulfilled order, [the Stream Analytics query](../analytics/query.sql) multiplies the quantity by the unit price in cents. It writes the result to the analytics container in the orderdb database.

To find the top sellers, run [revenue by product](../analytics/revenue-by-product.sql) in Cosmos DB Data Explorer against that container. The query groups sales by product ID because the order items omit names and categories. Sort the results from highest to lowest revenue and divide the amounts in cents by 100 to report sales in CAD.

## Store Admin reports

Open Analytics in the updated Store Admin build. The two report choices load aggregate JSON files bundled with the app. The screenshots below show the local production build. The earlier AKS deployment supplied the underlying records for one of the reports.

| Report | Fulfilled orders | Units | Revenue CAD | Average order CAD |
| --- | ---: | ---: | ---: | ---: |
| [Synthetic week](../screenshots/report-sample-week.png) · [Mobile](../screenshots/report-sample-mobile.png) | 7 | 16 | $8,889.84 | $1,269.98 |
| [Saved Azure order](../screenshots/report-39425.png) · [Mobile](../screenshots/report-39425-mobile.png) | 1 | 3 | $2,699.97 | $2,699.97 |

### How the weekly total balances

The [synthetic fixture](../analytics/sample-week.json) covers December 7–13 in Toronto. Nine orders include seven fulfilled, one pending and one processing. The last two statuses contribute no revenue. The 11 sales rows total $10,189.82 before deduplication. One $1,299.98 PlayStation line arrived twice with the same event ID. Counting it once leaves ten sold lines worth $8,889.84. The difference from the fulfilled order total is $0.00.

Gaming leads the sample at $3,249.95. The report keeps both AirPods prices from the orders, including the two units sold for $299.99 each. December 9 has no sales. Order 81007 belongs to December 13 in Toronto even though its UTC timestamp falls on December 14.

The [report generator](../analytics/reports.py) matches each sales row to the order ID, product ID and zero-based line index used by Makeline. It checks quantities, prices in integer cents, line totals and fulfillment timestamps before grouping. Missing lines, conflicting duplicates and unexpected sales stop the export. Daily, product and category breakdowns must each add up to the reported revenue. The browser rounds only the final average to the nearest cent.

The saved Azure report uses [order 39425](../analytics/order-39425.json) separately. Its product labels come from the documented checkout. It omits categories because the original events did not capture them. The report covers that order alone, even though a Toronto business date appears on the dashboard.

### Regenerate and verify

Use Python 3.9 or newer with Toronto time zone data. From the platform root, run `make evidence` to test the source files. With the sibling Store Admin checkout available, run these commands to regenerate and compare both exports.

```sh
python3 analytics/reports.py ../CST8915-Final/bestbuy-store-admin/public/reports
make reports-check
```

In Store Admin run `make check` and open the local build at `/#/analytics`. The local browser checks covered both reports at 320, 390, 768, 1024 and 1440 pixels. A one-cent mismatch triggered the error state and retry recovered. The browser requested no order or product APIs on this route. These snapshots cannot report later orders automatically. A live reporting API would need authenticated access and a reliable indication that all sales rows for the period have arrived.

## Live results for order 39425

On December 12, 2026 (Toronto time), a browser test placed one order through the AKS storefront. The [checkout](../screenshots/checkout-39425.png) showed a merchandise subtotal of $2,699.97 CAD. The sales query excludes estimated tax and shipping. Order Service returned HTTP 201 and [Store Front confirmed acceptance](../screenshots/accepted-39425.png).

While [Store Admin showed the order as pending](../screenshots/order-pending-39425.png), Cosmos DB showed status 0 and no sales rows for this order. After [fulfillment](../screenshots/order-complete-39425.png), the status changed to 2. The analytics container then held one record per line item.

| Product | Units | Expected from the order | Observed in Cosmos DB |
|---|---:|---:|---:|
| Apple MacBook Air M4 (1) | 1 | 1 × $1,399.99 | $1,399.99 |
| PlayStation 5 (4) | 2 | 2 × $649.99 | $1,299.98 |
| Total (CAD) | 3 | $2,699.97 | $2,699.97 |

The [saved Cosmos DB results](../analytics/order-39425.json) include the order before and after fulfillment, both sales records and the grouped query result. Timestamps are in UTC. The analytics container was empty before this test, so the grouped totals matched this one order. The MacBook led by $100.01 in revenue, even though the store sold twice as many consoles. A single test order cannot establish a broader sales trend.

## What the Go tests verified

| Product | Units | Unit price | Expected sales |
|---|---:|---:|---:|
| 4 · PlayStation 5 | 2 | $649.99 | $1,299.98 |
| 1 · MacBook Air M4 | 1 | $1,399.99 | $1,399.99 |
| **Total** | **3** | | **$2,699.97** |

Both [Makeline unit tests](../screenshots/analytics-tests.png) passed. The first calculated $2,699.97 CAD for the three units above. The second confirmed that a pending order generated no sales events. These tests used sample data. The live check above used the same quantities and prices.

## Check a live order against the sales records

1. Wait until Stream Analytics is running. In Store Front, order the quantities shown above. Record the order ID and check the saved prices while the order is still pending.
2. Run the query below in the analytics container. Replace REPLACE_WITH_ORDER_ID with the order ID and keep the quotation marks because the ID is a string. Expect zero rows before fulfillment.
3. Fulfill the order in Store Admin. In the orders container, check that the status changes to 2. After Makeline sends the events, analyticsPending should change to false. The flag tells you what Makeline did. You still need to check what Stream Analytics wrote.
4. Run the same query again for that order ID.

```sql
SELECT c.id, c.orderId, c.productId, c.quantity,
       c.unitPriceCents, c.revenueCents, c.fulfilledAt
FROM c WHERE c.orderId = "REPLACE_WITH_ORDER_ID"
```

5. Compare the results with the saved order. Each of the two line items should appear once. If the prices match the example, the two revenueCents values should add up to 269997 cents. Capture the source order and the query results.
6. Run the grouped query separately. Its totals include earlier sales across the catalogue, so they can exceed the total for this order.
