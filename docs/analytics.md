# How to check the sales figures

For each item in a fulfilled order, [the Stream Analytics query](../analytics/query.sql) multiplies the quantity by the unit price in cents. It writes the result to the analytics container in the orderdb database.

To find the top sellers, run [revenue by product](../analytics/revenue-by-product.sql) in Cosmos DB Data Explorer against that container. The query groups sales by product ID because the order items omit names and categories. Sort the results from highest to lowest revenue and divide the amounts in cents by 100 to report sales in CAD.

## What the Go tests verified

| Product | Units | Unit price | Expected sales |
|---|---:|---:|---:|
| 4 · PlayStation 5 | 2 | $649.99 | $1,299.98 |
| 1 · MacBook Air M4 | 1 | $1,399.99 | $1,399.99 |
| **Total** | **3** | | **$2,699.97** |

Both [Makeline unit tests](../screenshots/analytics-tests.png) passed. The first calculated $2,699.97 CAD for the three units above. The second confirmed that a pending order generated no sales events. These tests used sample data. The live check requires an order from the deployed store.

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
