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

-- select count(*) from core.fct_order where status = 'delivered';
-- 96478
-- select count(*) from mart.delivery_sla;
-- 96432
select count(*) from core.fct_order
where status = 'delivered' and approved_at is null;
-- 14
select count(*) from core.fct_order
where status = 'delivered' and delivered_carrier_at is null;
-- 2
select count(*) from core.fct_order
where status = 'delivered' and delivered_customer_at is null;
-- 8
select count(*) from core.fct_order
where status = 'delivered' and approved_at is null and
      delivered_customer_at < delivered_carrier_at;
-- 0
select count(*) from core.fct_order
where status = 'delivered' and
    not (approved_at is not null
        and delivered_carrier_at is not null
        and delivered_customer_at is not null
        and delivered_customer_at >= delivered_carrier_at);
-- 46


-- select COUNT(*) from mart.delivery_sla where handling_days < 0;
-- 674
-- select COUNT(*) from mart.delivery_sla where payment_days < 0;
-- 0
-- select COUNT(*) from mart.delivery_sla where transit_days < 0;
-- 20
-- select count(*) filter (where handling_days = -1), min(handling_days) from mart.delivery_sla;
-- count = 481, min = -171
-- select count(*) filter (where transit_days = -1), min(transit_days) from mart.delivery_sla;
-- count = 7, min = -16

-- mart.seller_performance
-- CREATE VIEW seller_performance AS (
--     seller_sk BIGINT PRIMARY KEY,
--     seller_id TEXT UNIQUE NOT NULL,
--     seller_state TEXT NOT NULL,
--     orders_count INTEGER,
--     items_count INTEGER,
--     revenue NUMERIC,
--     avg_delivery_days NUMERIC,
--     median_delivery_days NUMERIC,
--     p90_delivery_days NUMERIC,
--     late_orders INTEGER,
--     late_share_pct NUMERIC(5,2),
--     multi_seller_orders INTEGER,
--     multi_seller_share_pct NUMERIC(5,2)
-- );
-- CREATE VIEW mart.seller_performance AS
--    SELECT
--    FROM core.dim_seller
