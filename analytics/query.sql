SELECT
    eventId AS id,
    orderId,
    productId,
    productName,
    category,
    quantity,
    unitPriceCents,
    quantity * unitPriceCents AS revenueCents,
    fulfilledAt
INTO
    [sales-output]
FROM
    [orders-input]
WHERE
    status = 'Fulfilled'
    AND quantity > 0
    AND unitPriceCents >= 0