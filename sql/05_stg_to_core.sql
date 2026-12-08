-- core.dim_date
INSERT INTO core.dim_date (date, year, month, iso_day_of_week, is_weekend)
SELECT GENERATE_SERIES::date AS date,
       EXTRACT(YEAR FROM GENERATE_SERIES) AS year,
       EXTRACT(MONTH FROM GENERATE_SERIES) AS month,
       EXTRACT(ISODOW FROM GENERATE_SERIES) AS iso_day_of_week,
       EXTRACT(ISODOW FROM GENERATE_SERIES) IN (6, 7) AS is_weekend
FROM GENERATE_SERIES('2016-09-04'::date, '2018-11-12'::date, '1 day'::interval)
ON CONFLICT (date) DO NOTHING;

-- core.dim_geo
INSERT INTO core.dim_geo (zip_code_prefix, latitude, longitude, state, city)
SELECT geolocation_zip_code_prefix AS zip_code_prefix,
       AVG(geolocation_lat::numeric)::double precision AS latitude,
       AVG(geolocation_lng::numeric)::double precision AS longitude,
       MODE() WITHIN GROUP (ORDER BY geolocation_state) AS state,
       MODE() WITHIN GROUP (ORDER BY geolocation_city) AS city
FROM stg.geolocation
GROUP BY geolocation_zip_code_prefix
ON CONFLICT (zip_code_prefix) DO NOTHING;

-- core.dim_seller
INSERT INTO core.dim_seller (seller_id, zip_code_prefix, state, city)
SELECT seller_id, seller_zip_code_prefix, seller_state, seller_city
FROM stg.sellers
ON CONFLICT (seller_id) DO NOTHING;

-- core.dim_product
INSERT INTO core.dim_product (product_id, category_name, category_name_en, name_length,
                              description_length, photos_qty, weight_g,
                              length_cm, height_cm, width_cm)
SELECT p.product_id,
       p.product_category_name,
         pcnt.product_category_name_english,
       p.product_name_lenght::integer,
       p.product_description_lenght::integer,
       p.product_photos_qty::integer,
       p.product_weight_g::integer,
       p.product_length_cm::integer,
       p.product_height_cm::integer,
       p.product_width_cm::integer
FROM stg.products AS p
    LEFT JOIN stg.product_category_name_translation AS pcnt ON p.product_category_name = pcnt.product_category_name
ON CONFLICT (product_id) DO NOTHING;

-- core.dim_customer
INSERT INTO core.dim_customer (customer_id, customer_unique_id, zip_code_prefix, state, city)
SELECT customer_id,
       customer_unique_id,
       customer_zip_code_prefix,
       customer_state,
       customer_city
FROM stg.customers
ON CONFLICT (customer_id) DO NOTHING;

-- core.fct_order
INSERT INTO core.fct_order (order_id, customer_sk, status, purchase_at, approved_at, delivered_carrier_at, delivered_customer_at, estimated_delivery_date)
SELECT o.order_id,
       c.customer_sk,
       o.order_status,
       o.order_purchase_timestamp::timestamp,
       o.order_approved_at::timestamp,
       o.order_delivered_carrier_date::timestamp,
       o.order_delivered_customer_date::timestamp,
       o.order_estimated_delivery_date::date
FROM stg.orders AS o
    INNER JOIN core.dim_customer AS c ON o.customer_id = c.customer_id
ON CONFLICT (order_id) DO NOTHING;

-- core.fct_order_item
INSERT INTO core.fct_order_item (order_id, order_item_id, product_sk, seller_sk, shipping_limit_date, price, freight_value)
SELECT oi.order_id,
       oi.order_item_id::integer,
       p.product_sk,
       s.seller_sk,
       oi.shipping_limit_date::timestamp,
       oi.price::numeric,
       oi.freight_value::numeric
FROM stg.order_items AS oi
    INNER JOIN core.dim_product AS p ON oi.product_id = p.product_id
    INNER JOIN core.dim_seller AS s ON oi.seller_id = s.seller_id
ON CONFLICT (order_id, order_item_id) DO NOTHING;

INSERT INTO core.fct_payment (order_id, sequential, type, installments, value)
SELECT order_id,
       payment_sequential::integer,
       payment_type,
       payment_installments::integer,
       payment_value::numeric
FROM stg.order_payments
ON CONFLICT (order_id, sequential) DO NOTHING;

INSERT INTO core.fct_review (review_id, order_id, score, comment_title, comment_message, creation_date, answer_timestamp)
SELECT review_id,
       order_id,
       review_score::smallint,
       review_comment_title,
       review_comment_message,
       review_creation_date::timestamp,
       review_answer_timestamp::timestamp
FROM stg.order_reviews
ON CONFLICT (review_id, order_id) DO NOTHING;