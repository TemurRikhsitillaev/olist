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
INSERT INTO core.dim_product (product_id, category_name, name_length,
                              description_length, photos_qty, weight_g,
                              length_cm, height_cm, width_cm)
SELECT product_id,
       product_category_name,
       product_name_lenght::integer,
       product_description_lenght::integer,
       product_photos_qty::integer,
       product_weight_g::integer,
       product_length_cm::integer,
       product_height_cm::integer,
       product_width_cm::integer
FROM stg.products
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
INSERT INTO core.fct_order (order_id, customer_id, status, purchase_at, approved_at, delivered_carrier_at, delivered_customer_at, estimated_delivery_date)
SELECT order_id,
       customer_id,
       order_status,
       order_purchase_timestamp::timestamp,
       order_approved_at::timestamp,
       order_delivered_carrier_date::timestamp,
       order_delivered_customer_date::timestamp,
       order_estimated_delivery_date::date
FROM stg.orders
ON CONFLICT (order_id) DO NOTHING;

-- core.fct_order_item
INSERT INTO core.fct_order_item (order_id, order_item_id, product_id, seller_id, shipping_limit_date, price, freight_value)
SELECT order_id,
       order_item_id::integer,
       product_id,
       seller_id,
       shipping_limit_date::timestamp,
       price::numeric,
       freight_value::numeric
FROM stg.order_items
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

select count(*) as rows, count(distinct (review_id, order_id)) as cnt from core.fct_review;
-- rows - 99 224
-- cnt - 99 224