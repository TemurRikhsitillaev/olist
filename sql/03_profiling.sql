-- ============================================================
-- Фаза 1. Профилирование источника
-- ============================================================
--
-- Что это. Набор запросов, которыми выясняется, чему в данных можно
-- верить. Выполняется ПОСЛЕ загрузки в stg и ДО написания правил
-- перелива в core.
--
-- Зачем. Каждое найденное число превращается в решение, которое
-- попадёт в docs/s2t.md. Правила обработки брака нельзя придумать,
-- не посмотрев на брак.
--
-- Как заполнять. Под каждым комментарием пишешь свой запрос,
-- выполняешь, результат переносишь в docs/dataset.md словами —
-- число, что оно значит, какое решение из него следует.
--
-- Запуск: psql -h localhost -p 5432 -U postgres -d olist -f sql/03_profiling.sql
--
-- Важно: в stg все колонки text. Пустое значение — это '', а не NULL.
-- Проверять надо оба: NULLIF(TRIM(col), '') IS NULL
--
-- ============================================================


-- ============================================================
-- A. СКОЛЬКО ЗАГРУЗИЛОСЬ
-- ============================================================
-- Вопрос: совпало ли количество строк с файлами.
-- Решение: где не совпало — объяснить причину. Несовпадение без
-- объяснения означает потерю данных, это инцидент.

SELECT 'orders' AS t, COUNT(*) FROM stg.orders
UNION ALL SELECT 'order_items', COUNT(*) FROM stg.order_items
UNION ALL SELECT 'order_payments', COUNT(*) FROM stg.order_payments
UNION ALL SELECT 'order_reviews', COUNT(*) FROM stg.order_reviews
UNION ALL SELECT 'customers', COUNT(*) FROM stg.customers
UNION ALL SELECT 'sellers', COUNT(*) FROM stg.sellers
UNION ALL SELECT 'products', COUNT(*) FROM stg.products
UNION ALL SELECT 'category_translation', COUNT(*) FROM stg.product_category_name_translation
UNION ALL SELECT 'geolocation', COUNT(*) FROM stg.geolocation
ORDER BY 1;


-- ============================================================
-- B. УНИКАЛЬНОСТЬ БИЗНЕС-КЛЮЧЕЙ
-- ============================================================
-- Вопрос: находит ли предполагаемый ключ ровно одну строку.
-- Техника: COUNT(*) против COUNT(DISTINCT ключ). Для составного —
-- COUNT(DISTINCT (col1, col2)).
-- Решение: если не совпало — нужна дедупликация в core, и надо
-- понять, дубли это полные копии или разные версии строки.

-- B1. orders.order_id
SELECT COUNT(*) AS rows, COUNT(DISTINCT order_id) AS unique_order_id
FROM stg.orders;
-- rows = 99 441, unique_order_id = 99 441


-- B2. orders.customer_id — ожидаешь уникальность, проверь
SELECT COUNT(*) AS rows, COUNT(DISTINCT customer_id) AS unique_customer_id
FROM stg.orders;
-- rows = 99 441, unique_customer_id = 99 441

-- B3. order_items: order_id + order_item_id
--     Заодно посмотри COUNT(DISTINCT order_item_id) отдельно —
--     увидишь, почему ключ составной.
SELECT COUNT(*) AS rows,
       COUNT(DISTINCT order_id) AS unique_order_id,
       COUNT(DISTINCT order_item_id) AS unique_order_item_id,
       COUNT(DISTINCT (order_id, order_item_id)) AS cnt
FROM stg.order_items;
-- rows = 112 650, unique_order_id = 98 666, unique_order_item_id = 21, cnt = 112 650

-- B4. order_payments: order_id + payment_sequential
SELECT COUNT(*) AS rows,
       COUNT(DISTINCT order_id) AS unique_order_id,
       COUNT(DISTINCT (order_id, payment_sequential)) AS cnt
FROM stg.order_payments;
-- rows = 103 886, unique_order_id = 99 440, cnt = 103 886


-- B5. order_reviews.review_id — здесь будет неожиданное.
--     Если не уникален, найди пример: один review_id, несколько строк.
--     Посмотри, чем эти строки отличаются, и реши, что это значит.
SELECT COUNT(*) AS rows,
       COUNT(DISTINCT review_id) AS unique_review_id,
       COUNT(review_id) - COUNT(DISTINCT review_id) AS duplicated_review_id,
       COUNT(DISTINCT order_id) AS unique_order_id,
       COUNT(DISTINCT (review_id, order_id)) AS cnt
FROM stg.order_reviews;
-- rows = 99 224, unique_review_id = 98 410, duplicated_review_id = 814, unique_order_id = 98 673, cnt = 99 224

SELECT review_id,
       COUNT(*)                                AS rows,
       COUNT(DISTINCT order_id)                AS d_order,
       COUNT(DISTINCT review_score)            AS d_score,
       COUNT(DISTINCT review_comment_title)    AS d_title,
       COUNT(DISTINCT review_comment_message)  AS d_message,
       COUNT(DISTINCT review_creation_date)    AS d_created,
       COUNT(DISTINCT review_answer_timestamp) AS d_answer
FROM stg.order_reviews
GROUP BY review_id
HAVING COUNT(*) > 1
LIMIT 10;
-- некоторые заказы имеют по 2 отзыва


-- B6. customers.customer_id
SELECT COUNT(*) AS rows,
       COUNT(DISTINCT customer_id) AS unique_customer_id,
       COUNT(DISTINCT customer_unique_id) AS unique_customer_unique_id
FROM stg.customers;
-- rows = 99 441, customer_id = 99 441, unique_customer_unique_id = 96 096

-- B7. sellers.seller_id
SELECT COUNT(*) AS rows,
       COUNT(DISTINCT seller_id) AS unique_seller_id
FROM stg.sellers;
-- rows = 3 095, unique_seller_id = 3 095

-- B8. products.product_id
SELECT COUNT(*) AS rows,
       COUNT(DISTINCT product_id) AS unique_product_id
FROM stg.products;
-- rows = 32 951, unique_product_id = 32 951

-- B9. product_category_name_translation.product_category_name
SELECT COUNT(*) AS rows,
       COUNT(DISTINCT product_category_name) AS unique_product_category_name
FROM stg.product_category_name_translation;
-- rows = 71, product_category_name = 71


-- B10. geolocation.geolocation_zip_code_prefix
--      Здесь уникальности не будет. Вопрос в другом: сколько
--      координат приходится на один индекс — максимум и среднее.
--      Решение: как сворачивать до одной точки на зону в dim_geo.
SELECT COUNT(*) AS rows,
       COUNT(DISTINCT geolocation_zip_code_prefix) AS unique_geolocation_zip_code_prefix
FROM stg.geolocation;
-- rows = 1 000 163, unique_geolocation_zip_code_prefix = 19 015

SELECT geolocation_zip_code_prefix, COUNT(*) AS cnt
FROM stg.geolocation
GROUP BY geolocation_zip_code_prefix
ORDER BY cnt DESC;
-- 24220 - 1146
-- 24230 - 1102


-- ============================================================
-- C. ПРОПУСКИ
-- ============================================================
-- Вопрос: в каких колонках и сколько пустых значений.
-- Техника: COUNT(*) FILTER (WHERE NULLIF(TRIM(col),'') IS NULL)
-- Решение по каждой колонке одно из трёх:
--   норма (NULL осмыслен) / брак (чинить) / обязательное поле (строку в rejected)

-- C1. orders: четыре даты + статус
SELECT order_status,
       COUNT(*) AS orders_count,
       COUNT(*) FILTER (WHERE order_purchase_timestamp IS NULL) AS null_purchase,
       COUNT(*) FILTER (WHERE order_approved_at IS NULL) AS null_approved,
       COUNT(*) FILTER (WHERE order_delivered_carrier_date IS NULL) AS null_delivered_carrier,
       COUNT(*) FILTER (WHERE order_delivered_customer_date IS NULL) AS null_delivered_customer
FROM stg.orders
GROUP BY order_status;
-- order_status | orders_count | null_purchase | null_approved | null_delivered_carrier | null_delivered_customer
-- approved     | 2            | 0             | 0             | 2                      | 2
-- canceled     | 625          | 0             | 141           | 550                    | 619
-- created      | 5            | 0             | 5             | 5                      | 5
-- delivered    | 96478        | 0             | 14            | 2                      | 8
-- invoiced     | 314          | 0             | 0             | 314                    | 314
-- processing   | 301          | 0             | 0             | 301                    | 301
-- shipped      | 1107         | 0             | 0             | 0                      | 1107
-- unavailable  | 609          | 0             | 0             | 609                    | 609


-- SELECT COUNT(*) FILTER (WHERE customer_id IS NULL) AS null_customers,
--        COUNT(*) FILTER (WHERE order_status IS NULL) AS null_order_status,
--        COUNT(*) FILTER (WHERE order_purchase_timestamp IS NULL) AS null_order_purchase_timestamp,
--        COUNT(*) FILTER (WHERE order_approved_at IS NULL) AS null_order_approved_at,
--        COUNT(*) FILTER (WHERE order_delivered_carrier_date IS NULL) AS null_order_delivered_carrier_date,
--        COUNT(*) FILTER (WHERE order_delivered_customer_date IS NULL) AS null_order_delivered_customer_date,
--        COUNT(*) FILTER (WHERE order_estimated_delivery_date IS NULL) AS null_order_estimated_delivery_date
-- FROM stg.orders;
-- null_customers -                     0
-- null_order_status -                  0
-- null_order_purchase_timestamp -      0
-- null_order_approved_at -             160
-- null_order_delivered_carrier_date -  1783
-- null_order_delivered_customer_date - 2965
-- null_order_estimated_delivery_date - 0

SELECT COUNT(*) AS rows,
       ROUND(100.0 * COUNT(*) FILTER (WHERE order_approved_at IS NULL) / COUNT(*), 2) AS null_order_approved_at_part,
       ROUND(100.0 * COUNT(*) FILTER (WHERE order_delivered_carrier_date IS NULL) / COUNT(*), 2) AS null_order_delivered_carrier_date_part,
       ROUND(100.0 * COUNT(*) FILTER (WHERE order_delivered_customer_date IS NULL) / COUNT(*), 2) AS null_order_delivered_customer_date
FROM stg.orders;
-- null_order_approved_at_part -            0.16
-- null_order_delivered_carrier_date_part - 1.79
-- null_order_delivered_customer_date -     2.98

SELECT COUNT(*) AS rows,
       COUNT(*) FILTER (WHERE order_id IS NULL) AS null_order_id,
       COUNT(*) FILTER (WHERE order_item_id IS NULL) AS null_order_item_id,
       COUNT(*) FILTER (WHERE product_id IS NULL) AS null_product_id,
       COUNT(*) FILTER (WHERE seller_id IS NULL) AS null_seller_id,
       COUNT(*) FILTER (WHERE shipping_limit_date IS NULL) AS null_shipping_limit_date,
       COUNT(*) FILTER (WHERE price IS NULL) AS null_price,
       COUNT(*) FILTER (WHERE freight_value IS NULL) AS null_freight_value
FROM stg.order_items;

-- C2. products: категория и габариты
SELECT COUNT(*) AS rows,
       COUNT(*) FILTER (WHERE product_category_name IS NULL) AS null_product_category_name,
       COUNT(*) FILTER (WHERE product_name_lenght IS NULL) AS null_product_name_lenght,
       COUNT(*) FILTER (WHERE product_description_lenght IS NULL) AS null_product_description_lenght,
       COUNT(*) FILTER (WHERE product_photos_qty IS NULL) AS null_product_photos_qty,
       COUNT(*) FILTER (WHERE product_weight_g IS NULL) AS null_product_weight_g,
       COUNT(*) FILTER (WHERE product_length_cm IS NULL) AS null_product_length_cm,
       COUNT(*) FILTER (WHERE product_height_cm IS NULL) AS null_product_height_cm,
       COUNT(*) FILTER (WHERE product_width_cm IS NULL) AS null_product_width_cm
FROM stg.products;
-- null_product_category_name -      610
-- null_product_name_lenght -        610
-- null_product_description_lenght - 610
-- null_product_photos_qty -         610
-- null_product_weight_g -           2
-- null_product_length_cm -          2
-- null_product_height_cm -          2
-- null_product_width_cm -           2

SELECT COUNT(*) FILTER (WHERE product_category_name IS NULL AND product_name_lenght IS NULL AND product_description_lenght IS NULL AND product_photos_qty IS NULL) AS naming,
       COUNT(*) FILTER (WHERE product_weight_g IS NULL AND product_length_cm IS NULL AND product_height_cm IS NULL AND product_width_cm IS NULL) AS dimensions
FROM stg.products;
-- naming -     610
-- dimensions - 2

-- C3. order_reviews: заголовок и текст отзыва
SELECT COUNT(*) AS rows,
       COUNT(*) FILTER (WHERE review_comment_title IS NULL) AS null_title,
       ROUND(100.0 * COUNT(*) FILTER (WHERE review_comment_title IS NULL) / COUNT(*), 2) AS null_title_part,
       COUNT(*) FILTER (WHERE review_comment_message IS NULL) AS null_message,
       ROUND(100.0 * COUNT(*) FILTER (WHERE review_comment_message IS NULL) / COUNT(*), 2) AS null_message_part
FROM stg.order_reviews;

-- C4. customers, sellers: город, штат, индекс
SELECT COUNT(*) FILTER (WHERE customer_zip_code_prefix IS NULL) AS null_customer_zip_code_prefix,
       COUNT(*) FILTER (WHERE customer_state IS NULL) AS null_customer_state,
       COUNT(*) FILTER (WHERE customer_city IS NULL) AS null_customer_city
FROM stg.customers;
-- null_customer_zip_code_prefix - 0
-- null_customer_state - 0
-- null_customer_city - 0

SELECT COUNT(*) FILTER (WHERE seller_zip_code_prefix IS NULL) AS null_seller_zip_code_prefix,
       COUNT(*) FILTER (WHERE seller_state IS NULL) AS null_seller_state,
       COUNT(*) FILTER (WHERE seller_city IS NULL) AS null_seller_city
FROM stg.sellers;
-- null_seller_zip_code_prefix - 0
-- null_seller_state - 0
-- null_seller_city - 0


-- ============================================================
-- D. СПРАВОЧНИКИ ЗНАЧЕНИЙ
-- ============================================================
-- Вопрос: какие значения вообще встречаются и в каком количестве.
-- Решение: список допустимых значений пойдёт в проверку качества
-- (accepted_values). Всё, чего в списке нет, в будущих загрузках
-- должно считаться браком.

-- D1. orders.order_status с количеством по каждому
--     Отдельно реши: какие статусы считать завершёнными для метрик
--     по доставке.
SELECT order_status, COUNT(*) AS cnt
FROM stg.orders
GROUP BY order_status;
-- shipped - 1107
-- unavailable - 609
-- invoiced - 314
-- created - 5
-- approved - 2
-- processing - 301
-- delivered - 96478
-- canceled - 625
-- delivered - этот статус должен быть завершённым для метрик по доставке.


-- D2. order_payments.payment_type
SELECT payment_type, COUNT(*) AS cnt
FROM stg.order_payments
GROUP BY payment_type;
-- not_defined - 3
-- boleto -      19784
-- debit_card -  1529
-- voucher -     5775
-- credit_card - 76795
SELECT p.order_id, o.order_status
FROM stg.order_payments AS p
    INNER JOIN stg.orders AS o ON p.order_id = o.order_id
WHERE p.payment_type = 'not_defined';


-- D3. order_reviews.review_score
SELECT review_score, COUNT(*) AS cnt
FROM stg.order_reviews
GROUP BY review_score
ORDER BY review_score;
-- 1 - 11424
-- 2 - 3151
-- 3 - 8179
-- 4 - 19142
-- 5 - 57328


-- D4. order_payments.payment_installments — диапазон значений
SELECT payment_installments, COUNT(*) AS cnt
FROM stg.order_payments
GROUP BY payment_installments
ORDER BY cnt DESC;
-- 1 - 52546
-- 2 - 12413
-- ...


-- ============================================================
-- E. ЛОГИКА И ДИАПАЗОНЫ
-- ============================================================
-- Вопрос: не противоречат ли данные сами себе.
-- Это самая содержательная часть. Пропуски и справочники находят
-- отсутствие данных, а здесь находится неправда в данных.
-- Техника: даты в формате YYYY-MM-DD HH:MM:SS сравниваются как
-- текст корректно, приводить типы не обязательно.

-- E1. Границы календаря dim_date по пяти полям дат в orders.
--     Решение: границы для dim_date.
SELECT MIN(LEAST(order_purchase_timestamp, order_approved_at, order_delivered_carrier_date, order_delivered_customer_date, order_estimated_delivery_date)) AS least_date,
       MAX(GREATEST(order_purchase_timestamp, order_approved_at, order_delivered_carrier_date, order_delivered_customer_date, order_estimated_delivery_date)) AS greatest_date
FROM stg.orders;
-- least_date -    2016-09-04 21:15:19
-- greatest_date - 2018-11-12 00:00:00


-- E2. Заказы со статусом delivered, у которых пустая дата вручения.
--     По логике — ноль. Если не ноль, статус не означает того,
--     что кажется.
SELECT COUNT(*) AS rows
FROM stg.orders
WHERE order_status = 'delivered' AND order_delivered_customer_date IS NULL;
-- Заказы которые были доставлены, но не имеют дату вручения клиенту - 8


-- E3. Заказы со статусом canceled, у которых дата вручения заполнена.
SELECT COUNT(*) AS rows
FROM stg.orders
WHERE order_status = 'canceled' AND order_delivered_customer_date IS NOT NULL;
-- Заказы которые были отменены и имеют дату вручения клиенту - 6


-- E4. Вручение раньше покупки.
SELECT COUNT(*) AS cnt
FROM stg.orders
WHERE order_purchase_timestamp > order_delivered_customer_date;
-- Нет заказов у которых дата покупки после даты доставки клиенту


-- E5. Обещанная дата доставки раньше даты покупки.
SELECT COUNT(*) AS cnt
FROM stg.orders
WHERE order_purchase_timestamp > order_estimated_delivery_date;
-- Нет заказов у которых дата покупки после обещанной даты доставки


-- E6. order_items: нулевые и отрицательные price и freight_value.
SELECT COUNT(*) AS cnt
FROM stg.order_items
WHERE price::numeric <= 0 OR freight_value::numeric <= 0;
-- У 383 товаров в заказах freight_value равен 0


-- E7. Сходится ли сумма платежей по заказу со стоимостью позиций.
--     Техника: две группировки по order_id, соединить, сравнить.
--     Небольшие расхождения ожидаемы, важен порядок величины
--     и количество заказов с расхождением.

-- В order_items 98 666 заказов, в orders 99 441 заказов, в order_payments 99 440 заказов.
-- Отсюда следует что 775 заказов без продуктов и 1 заказ без платежа.
-- Будут сравниваться заказы у которых есть продукты и платежи.

WITH orders_total_price AS (
    SELECT order_id, SUM(price::numeric) + SUM(freight_value::numeric) AS order_total_price
    FROM stg.order_items
    GROUP BY order_id
),
payments_total_price AS (
    SELECT order_id, SUM(payment_value::numeric) AS payment_total_price,
           STRING_AGG(DISTINCT payment_type, ', ' ORDER BY payment_type) AS payment_types
    FROM stg.order_payments
    GROUP BY order_id
),
groupped_orders_payments AS (
    SELECT o.order_id, o.order_total_price, p.payment_total_price,
       p.payment_total_price - o.order_total_price AS payment_order_difference,
       o.order_total_price - p.payment_total_price AS order_payment_difference,
       p.payment_types
    FROM orders_total_price AS o
        INNER JOIN payments_total_price AS p ON o.order_id = p.order_id
)

SELECT COUNT(*) AS orders_total,
       COUNT(*) FILTER (WHERE payment_order_difference = 0) AS equal_totals,
       COUNT(*) FILTER (WHERE payment_order_difference > 0) AS payment_more_order,
       COUNT(*) FILTER (WHERE order_payment_difference > 0) AS order_more_payment,
       COUNT(*) FILTER (WHERE payment_order_difference <> 0) AS unequal_totals
FROM groupped_orders_payments;

-- orders_total -       98 665
-- equal_totals -       98 089
-- payment_more_order - 367
-- order_more_payment - 209
-- unequal_totals -     576

-- SELECT COUNT(*) AS rows,
--        MIN(payment_order_difference) AS min_diff,
--        MAX(payment_order_difference) AS max_diff,
--        ROUND(AVG(payment_order_difference)::numeric, 2) AS avg_diff,
--        ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY payment_order_difference)::numeric, 2) AS median_diff
-- FROM groupped_orders_payments
-- WHERE payment_order_difference > 0;

-- rows -      367
-- min_diff -  0.01
-- max_diff -  182.81
-- avg_diff -  8.37
-- median_diff - 3.52

-- SELECT COUNT(*) AS rows,
--        MIN(order_payment_difference) AS min_diff,
--        MAX(order_payment_difference) AS max_diff,
--        ROUND(AVG(order_payment_difference)::numeric, 2) AS avg_diff,
--        ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY order_payment_difference)::numeric, 2) AS median_diff
-- FROM groupped_orders_payments
-- WHERE order_payment_difference > 0;

-- rows -        209
-- min_diff -    0.01
-- max_diff -    51.62
-- avg_diff -    0.96
-- median_diff - 0.01


-- ============================================================
-- F. ЦЕЛОСТНОСТЬ ССЫЛОК
-- ============================================================
-- Вопрос: есть ли ссылки на несуществующие записи.
-- Техника: LEFT JOIN, в WHERE правая сторона IS NULL.
-- Решение: выбрасывать такие строки, заводить заглушку «неизвестно»
-- или останавливать загрузку. Решение разное для разных связей.

-- F1. order_items.order_id → orders.order_id
SELECT COUNT(*)
FROM stg.order_items AS oi
    LEFT JOIN stg.orders AS o ON oi.order_id = o.order_id
WHERE o.order_id IS NULL;
-- 0 позиций ссылаются на несуществующие заказы


-- F2. order_items.product_id → products.product_id
SELECT COUNT(*)
FROM stg.order_items AS oi
    LEFT JOIN stg.products AS p ON oi.product_id = p.product_id
WHERE p.product_id IS NULL;
-- 0 позиций ссылаются на несуществующие продукты


-- F3. order_items.seller_id → sellers.seller_id
SELECT COUNT(*)
FROM stg.order_items AS oi
    LEFT JOIN stg.sellers AS s ON oi.seller_id = s.seller_id
WHERE s.seller_id IS NULL;
-- 0 позиций ссылаются на несуществующих продавцов


-- F4. orders.customer_id → customers.customer_id
SELECT COUNT(*)
FROM stg.orders AS o
    LEFT JOIN stg.customers AS c ON o.customer_id = c.customer_id
WHERE c.customer_id IS NULL;
-- 0 заказов ссылаются на несуществующих клиентов


-- F5. order_payments.order_id → orders.order_id
SELECT COUNT(*)
FROM stg.order_payments AS op
    LEFT JOIN stg.orders AS o ON op.order_id = o.order_id
WHERE o.order_id IS NULL;
-- 0 оплат ссылаются на несуществующие заказы


-- F6. order_reviews.order_id → orders.order_id
SELECT COUNT(*)
FROM stg.order_reviews AS reviews
    LEFT JOIN stg.orders AS o ON o.order_id = reviews.order_id
WHERE o.order_id IS NULL;
-- 0 отзывов ссылаются на несуществующие заказы


-- F7. products.product_category_name → справочник перевода
--     Здесь почти наверняка что-то найдётся.
SELECT COUNT(*) FROM stg.products WHERE product_category_name IS NULL;
-- У 610 продуктов нет названия категории, то есть NULL. В core сохранять исходные значения, включая NULL и если
-- буду делать группировку, продукты у которых нет названия категории добавить в отдельную группу например "No category"

WITH categories AS (
    SELECT DISTINCT product_category_name
    FROM stg.products
    WHERE product_category_name IS NOT NULL
)

SELECT *
FROM categories AS c
    LEFT JOIN stg.product_category_name_translation AS ct ON c.product_category_name = ct.product_category_name
WHERE ct.product_category_name IS NULL;
-- portateis_cozinha_e_preparadores_de_alimentos - NULL
-- pc_gamer -                                      NULL

-- У двух категорий нет перевода. В core сохранять исходные значения, включая NULL и если у этой категории нет перевода
-- на английском, то использовать португальскую.


-- F8. Обратная проверка: заказы, у которых нет ни одной позиции
--     в order_items. Такие бывают, и это говорит о статусах.
SELECT COUNT(*)
FROM stg.orders AS o
    LEFT JOIN stg.order_items AS oi ON o.order_id = oi.order_id
WHERE oi.order_id IS NULL;
-- 775 заказов у которых нет продуктов


-- ============================================================
-- G. РАСПРЕДЕЛЕНИЯ
-- ============================================================
-- Вопрос: как устроены данные, а не только что в них есть.
-- Решение: влияет на выбор задачи анализа.

-- G1. Сколько заказов приходится на одного customer_unique_id.
--     Группировка по человеку, потом группировка по количеству заказов.
--     Отсюда станет ясно, имеет ли смысл когортный анализ удержания.
SELECT COUNT(*) AS rows, COUNT(DISTINCT customer_unique_id) AS unique_customers FROM stg.customers;
-- Из 99 441 заказов 96 096 уникальных пользователей

WITH groupped_unique_customers AS (
    SELECT customer_unique_id,
           COUNT(*) AS orders_count
    FROM stg.customers
    GROUP BY customer_unique_id
),
groupped_orders_count AS (
    SELECT orders_count, COUNT(*) AS unique_customers_count
    FROM groupped_unique_customers
    GROUP BY orders_count
)

-- SELECT ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY  orders_count)::numeric, 2) AS median_cnt,
--        ROUND(AVG(orders_count)::numeric, 2) AS avg_cnt,
--        MAX(orders_count) AS max_cnt,
--        MIN(orders_count) AS min_cnt
-- FROM groupped_unique_customers;
-- median_cnt - 1
-- avg_cnt -    1.03
-- max_cnt -    17
-- min_cnt -    1

SELECT orders_count,
       unique_customers_count,
       ROUND(100.0 * unique_customers_count::numeric / SUM(unique_customers_count) OVER () , 3) AS customers_pct
FROM groupped_orders_count
ORDER BY orders_count DESC;
-- orders_count | unique_customers_count | customers_pct
-- 17           | 1                      |  0.001
-- 9            | 1                      |  0.001
-- 7            | 3                      |  0.003
-- 6            | 6                      |  0.006
-- 5            | 8                      |  0.008
-- 4            | 30                     |  0.031
-- 3            | 203                    |  0.211
-- 2            | 2745                   |  2.857
-- 1            | 93099                  | 96.881


-- G2. Сколько позиций в заказе: распределение.
WITH groupped_order AS (
    SELECT o.order_id, COUNT(oi.product_id) AS products_count
    FROM stg.orders AS o
        LEFT JOIN stg.order_items AS oi ON o.order_id = oi.order_id
    GROUP BY o.order_id
)
-- SELECT ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY products_count)::numeric, 2) AS median_cnt,
--        ROUND(AVG(products_count)::numeric, 2) AS avg_cnt,
--        ROUND(MAX(products_count)::numeric, 2) AS max_cnt,
--        ROUND(MIN(products_count)::numeric, 2) AS min_cnt
-- FROM groupped_order;
-- median_cnt - 1
-- avg_cnt -    1.13
-- max_cnt -    21
-- min_cnt -    0

SELECT products_count, COUNT(*) AS cnt
FROM groupped_order
GROUP BY products_count
ORDER BY products_count DESC;
-- products_count |   cnt
--             21 |     1
--             20 |     2
--             15 |     2
--             14 |     2
--             13 |     1
--             12 |     5
--             11 |     4
--             10 |     8
--              9 |     3
--              8 |     8
--              7 |    22
--              6 |   198
--              5 |   204
--              4 |   505
--              3 |  1322
--              2 |  7516
--              1 | 88863
--              0 |   775


-- G3. Заказы по месяцам — видно ли всплески (ноябрь 2017).
WITH orders_groupped_month AS (
    SELECT DATE_TRUNC('month', order_purchase_timestamp::timestamp)::date AS month,
           COUNT(*) AS orders_count
    FROM stg.orders
    GROUP BY 1
)
SELECT *
FROM orders_groupped_month
ORDER BY 1;
-- month      | orders_count
-- 2016-09-01 |            4
-- 2016-10-01 |          324
-- 2016-12-01 |            1
-- 2017-01-01 |          800
-- 2017-02-01 |         1780
-- 2017-03-01 |         2682
-- 2017-04-01 |         2404
-- 2017-05-01 |         3700
-- 2017-06-01 |         3245
-- 2017-07-01 |         4026
-- 2017-08-01 |         4331
-- 2017-09-01 |         4285
-- 2017-10-01 |         4631
-- 2017-11-01 |         7544
-- 2017-12-01 |         5673
-- 2018-01-01 |         7269
-- 2018-02-01 |         6728
-- 2018-03-01 |         7211
-- 2018-04-01 |         6939
-- 2018-05-01 |         6873
-- 2018-06-01 |         6167
-- 2018-07-01 |         6292
-- 2018-08-01 |         6512
-- 2018-09-01 |           16
-- 2018-10-01 |            4