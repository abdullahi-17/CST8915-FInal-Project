SELECT c.productId,
       SUM(c.quantity) AS unitsSold,
       SUM(c.revenueCents) AS revenueCents
FROM c
GROUP BY c.productId
