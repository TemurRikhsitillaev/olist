-- mart.delivery_sla
INSERT INTO mart.delivery_sla(order_id, purchase_at, approved_at, delivered_carrier_at, delivered_customer_at, estimated_delivery_date,
                              payment_days, handling_days, transit_days, delivery_days, estimated_days, deviation_days,
                              is_late, purchase_year, purchase_month, customer_state, items_count, sellers_count, categories_count)
WITH orders AS (
    SELECT o.order_id, o.purchase_at, o.delivered_carrier_at, o.delivered_customer_at, o.estimated_delivery_date, o.approved_at,
           (o.approved_at::date - o.purchase_at::date) AS payment_days,
           (o.delivered_carrier_at::date - o.approved_at::date) AS handling_days,
           (o.delivered_customer_at::date - o.delivered_carrier_at::date) AS transit_days,
           (o.delivered_customer_at::date - o.purchase_at::date) AS delivery_days,
           (o.estimated_delivery_date - o.purchase_at::date) AS estimated_days,
           (o.delivered_customer_at::date - o.estimated_delivery_date) AS deviation_days,
           (o.delivered_customer_at::date - o.estimated_delivery_date) > 0 AS is_late,
           EXTRACT(YEAR FROM o.purchase_at) AS purchase_year,
           EXTRACT(MONTH FROM o.purchase_at) AS purchase_month,
           c.state AS customer_state
    FROM core.fct_order AS o
        JOIN core.dim_customer AS c ON o.customer_sk = c.customer_sk
-- Исключены 23 заказа со статусом delivered, у которых отсутствует хотя бы одна из меток времени: 14 без одобрения оплаты,
-- 8 без даты вручения, 1 без передачи перевозчику.
    WHERE o.status = 'delivered' AND
          o.approved_at IS NOT NULL AND
          o.delivered_carrier_at IS NOT NULL AND
          o.delivered_customer_at IS NOT NULL AND
          o.delivered_customer_at >= o.delivered_carrier_at
),
order_items AS (
    SELECT oi.order_id,
           COUNT(*) AS items_count,
           COUNT(DISTINCT p.category_name) AS categories_count,
           COUNT(DISTINCT oi.seller_sk) AS sellers_count
    FROM core.fct_order_item AS oi
        JOIN core.dim_product AS p ON oi.product_sk = p.product_sk
    GROUP BY oi.order_id
)

SELECT o.order_id, o.purchase_at, o.approved_at, o.delivered_carrier_at, o.delivered_customer_at, o.estimated_delivery_date,
       o.payment_days, o.handling_days, o.transit_days, o.delivery_days, o.estimated_days, o.deviation_days, o.is_late, o.purchase_year, o.purchase_month,
       o.customer_state, oi.items_count,  oi.sellers_count, oi.categories_count
FROM orders AS o
    JOIN order_items AS oi ON o.order_id = oi.order_id;
