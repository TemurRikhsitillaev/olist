-- Что определяет время перевозки: расстояние продавец → покупатель.

WITH orders_customers_geo AS (
    SELECT mdsla.order_id,
           cdg.state AS customer_state,
           cdg.city AS customer_city,
           cdg.zip_code_prefix AS customer_zip_code_prefix,
           cdg.latitude AS customer_latitude,
           cdg.longitude AS customer_longitude,
           mdsla.sellers_count
    FROM mart.delivery_sla AS mdsla
             LEFT JOIN core.fct_order AS cfo ON mdsla.order_id = cfo.order_id
             LEFT JOIN core.dim_customer AS cdc ON cfo.customer_sk = cdc.customer_sk
             LEFT JOIN core.dim_geo AS cdg ON cdc.zip_code_prefix = cdg.zip_code_prefix
),
orders_single_sellers_geo AS (
    SELECT mdsla.order_id,
           MIN(cds.seller_id) AS seller_id,
           MIN(cds.zip_code_prefix) AS seller_zip_code_prefix,
           MIN(cds.state) AS seller_state,
           MIN(cds.city) AS seller_city,
           MIN(cdg.latitude) AS seller_latitude,
           MIN(cdg.longitude) AS seller_longitude
    FROM mart.delivery_sla AS mdsla
             LEFT JOIN core.fct_order_item AS cfoi ON mdsla.order_id = cfoi.order_id
             LEFT JOIN core.dim_seller AS cds ON cfoi.seller_sk = cds.seller_sk
             LEFT JOIN core.dim_geo AS cdg ON cds.zip_code_prefix = cdg.zip_code_prefix
    GROUP BY mdsla.order_id
    HAVING COUNT(DISTINCT cds.seller_id) = 1
),
distances AS (
    SELECT d.order_id, d.transit_days, d.estimated_days, d.is_late, d.sellers_count,
           c.customer_latitude, c.customer_longitude,
           s.seller_latitude, s.seller_longitude,
           2 * 6371 * asin(sqrt(
                   power(sin(radians(s.seller_latitude - c.customer_latitude) / 2), 2) +
                   cos(radians(c.customer_latitude)) * cos(radians(s.seller_latitude)) *
                   power(sin(radians(s.seller_longitude - c.customer_longitude) / 2), 2)
           )) AS distance_km
    FROM mart.delivery_sla AS d
        JOIN orders_customers_geo AS c ON d.order_id = c.order_id
        JOIN orders_single_sellers_geo AS s ON d.order_id = s.order_id
    WHERE c.customer_latitude IS NOT NULL AND s.seller_latitude IS NOT NULL
)

SELECT CASE WIDTH_BUCKET(distance_km, ARRAY[50, 200, 500, 1500])
           WHEN 0 THEN '< 50 km'
           WHEN 1 THEN '50-200 km'
           WHEN 2 THEN '200-500 km'
           WHEN 3 THEN '500-1500 km'
           WHEN 4 THEN '> 1500 km'
           END AS distance_bucket,
       COUNT(*) AS count_orders,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY distance_km) AS median_distance_km,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY transit_days) AS median_transit_days,
       PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY transit_days) AS p90_transit_days,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY estimated_days) AS median_estimated_days,
       ROUND(100.0 * COUNT(*) FILTER (WHERE is_late) / COUNT(*), 2) AS late_percentage
FROM distances
GROUP BY WIDTH_BUCKET(distance_km, ARRAY[50, 200, 500, 1500])
ORDER BY WIDTH_BUCKET(distance_km, ARRAY[50, 200, 500, 1500]);

--  расстояние     заказов   медиана   перевозка   перевозка   обещание   опоздания
--                             км       медиана       p90       медиана
--  -------------  --------  --------  ----------  ----------  ---------  ---------
--  < 50 км          11 615        19           2           6         14       4,47%
--  50-200 км        12 727       103           3          10         18       4,70%
--  200-500 км       29 802       355           7          16         23       6,47%
--  500-1500 км      31 862       777           9          21         27       7,55%
--  > 1500 км         8 700     2 120          14          30         33      11,76%

