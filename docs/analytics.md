# How to check the sales figures

Stream Analytics runs [the transformation](../analytics/query.sql) on individual items from fulfilled orders. It multiplies quantity by the price in cents. The second query, [revenue by product](../analytics/revenue-by-product.sql), runs in Cosmos DB Data Explorer against orderdb → analytics. Sort the returned rows by revenue in descending order for the manager. Divide cents by 100 to show CAD. Products are identified by ID because the order items do not include names or categories.

## Expected example from the Go calculation test

| Product | Units | Unit price | Expected sales |
|---|---:|---:|---:|
| 4 · PlayStation 5 | 2 | $649.99 | $1,299.98 |
| 1 · MacBook Air M4 | 1 | $1,399.99 | $1,399.99 |
| **Total** | **3** | | **$2,699.97** |

The calculation and pending-order unit tests passed. These figures are expected values for the example, not a live sales report.

## Live reconciliation procedure

1. Once Stream Analytics is running, place an order with the quantities above. Record its order ID and check the saved item prices. Leave the order pending first.
2. Filter the analytics container to this order ID. It should have no sales rows before fulfillment.
3. Fulfill it in Store Admin. Check status 2 in the orders container. After publication, analyticsPending should become false. This flag alone does not confirm delivery to the analytics container.
4. In the analytics container, replace REPLACE_WITH_ORDER_ID with the actual ID. The order ID is a string.

```sql
SELECT c.id, c.orderId, c.productId, c.quantity,
       c.unitPriceCents, c.revenueCents, c.fulfilledAt
FROM c WHERE c.orderId = "REPLACE_WITH_ORDER_ID"
```

5. Compare the two lines against the source order, check that each appears once and confirm the sum is 269997 cents if the prices are unchanged. Capture both results. Run the grouped query separately for the full catalogue. Historical sales will affect those totals.
