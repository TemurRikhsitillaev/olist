-- Что определяет время перевозки: расстояние продавец → покупатель.
-- Решает: учитывает ли обещанный срок этот фактор. Если нет — где искать опоздания.
--
-- Выборка: 94 706 заказов из 96 432 (98,2%) — только с одним продавцом и координатами
-- обеих сторон. Исключения и их причины: docs/dataset.md, находка 9.
-- Расстояние по прямой (гаверсинус) — нижняя оценка, посылка едет по дорогам.
-- Вес заказа не считался, это следующий фактор.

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
    SELECT d.order_id, d.transit_days, d.estimated_days, d.is_late, d.sellers_count, d.delivery_days,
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
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY delivery_days) AS median_delivery_days,
       PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY delivery_days) AS p90_delivery_days,
       ROUND(100.0 * COUNT(*) FILTER (WHERE is_late) / COUNT(*), 2) AS late_percentage,
       -- доля заказов, которые не уложились бы и в p90 + 3 дня для своей группы
       COUNT(*) FILTER (WHERE delivery_days > 37) AS count_gt_37,
       ROUND(100.0 * COUNT(*) FILTER (WHERE delivery_days > 37) / COUNT(*), 2) AS percentage_gt_37
FROM distances
GROUP BY WIDTH_BUCKET(distance_km, ARRAY[50, 200, 500, 1500])
ORDER BY WIDTH_BUCKET(distance_km, ARRAY[50, 200, 500, 1500]);

--  Обещанный срок против фактической доставки, по расстоянию продавец → покупатель.
--
--  расстояние     заказов   медиана  доставка  доставка  обещание    запас   опоздания
--                             км      медиана     p90     медиана   над p90
--  -------------  --------  -------  --------  --------  --------  -------  ---------
--  < 50 км          11 615       19         5        11        14       +3      4,47%
--  50-200 км        12 727      103         6        15        18       +3      4,70%
--  200-500 км       29 802      355        10        21        23       +2      6,47%
--  500-1500 км      31 862      777        13        25        27       +2      7,55%
--  > 1500 км         8 700    2 120        18        34        33       -1     11,76%
--
--  Перевозка отдельно — именно она создаёт разброс:
--
--  расстояние      медиана   p90   разброс
--  -------------  --------  ----  --------
--  < 50 км               2     6         4
--  50-200 км             3    10         7
--  200-500 км            7    16         9
--  500-1500 км           9    21        12
--  > 1500 км            14    30        16
--
-- Как читается:
--
--   1. Запас обещания над p90 доставки сжимается: +3, +3, +2, +2, -1 дня.
--      У заказов дальше 1500 км обещание на день КОРОЧЕ их же девяностого
--      процентиля — то есть больше десятой части этих заказов опоздает
--      неизбежно, по построению. Измеренные 11,76% это подтверждают.
--
--   2. Доля опозданий следует за запасом монотонно, без исключений:
--      запас      +3      +3      +2      +2      -1
--      опоздания  4,47%   4,70%   6,47%   7,55%   11,76%
--
--   3. Механизм: разброс перевозки (p90 - медиана) растёт вчетверо, с 4 до 16
--      дней, а обещание — только в 2,4 раза, с 14 до 33. Срок прибавляется
--      так, будто разброс остался прежним.
--
-- Вывод: расстояние увеличивает не столько время доставки, сколько его разброс.
-- Обещанный срок считается от типичного случая, поэтому у дальних заказов
-- не остаётся запаса на плохой день, а на самых дальних запаса нет вообще.
-- Они опаздывают в 2,6 раза чаще близких: 11,76% против 4,47%.
-- Заказы дальше 500 км — 42,8% объёма и 53% всех опозданий.
--
-- Что это даёт рекомендации: чтобы дать дальним заказам такой же запас, как
-- близким, срок должен быть 34 + 3 = 37 дней вместо 33. Четыре лишних дня
-- для 9% заказов, остальным срок не меняется.
--
-- Проверка: 11615*4,47% + 12727*4,70% + 29802*6,47% + 31862*7,55% + 8700*11,76%
-- = 6 474 опоздавших. По всей витрине 6 533. Разница — заказы с несколькими
-- продавцами, исключённые из этой выборки. Сходится.


-- Сколько опозданий осталось бы в самой дальней группе, если обещать ей 37 дней
-- (её p90 доставки 34 плюс тот же запас в 3 дня, какой есть у близких заказов):
--
--   заказов дальше 1500 км ..................... 8 700
--   из них идут дольше 37 дней ................. 626  = 7,2%
--   из них опоздали при текущем сроке 33 дня ... 547  = 6,29% группы
--
-- То есть перерасчёт снизил бы опоздания в этой группе с 11,76% до 7,2% —
-- минус 4,6 процентных пункта, или минус 39% относительно. До уровня близких
-- заказов (4,47%) это не доводит: за пределами p90 у дальних маршрутов хвост
-- тяжелее, и три дня сверху покрывают меньшую долю, чем у близких.
--
-- И 626 - 547 = 79 заказов шли дольше 37 дней, но НЕ опоздали: их личное
-- обещание уже было больше 37. Значит внутри группы сроки разные, и речь
-- не о том, чтобы поднять всем до 37, а о том, чтобы поднять нижнюю границу.
--
--  Дольше 37 дней идут 2 139 заказов геовыборки (2,26%): 39 / 58 / 554 / 862 / 626
--  по группам от ближней к дальней. Для дальней группы 7,2% — это прогноз опозданий
--  после перерасчёта. Для остальных это доля, которая опоздала бы даже при обещании
--  37 дней всем, то есть неустранимый хвост: политика сроков опоздания не обнуляет.