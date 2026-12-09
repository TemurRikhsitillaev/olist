-- Из чего складывается время доставки: платёж, сборка у продавца, перевозка.
-- Решает: куда вообще смотреть — в логистику или в работу продавцов.
SELECT COUNT(payment_days) AS count_payment_days,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY payment_days) AS median_payment_days,
       PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY payment_days) AS p90_payment_days,
       COUNT(handling_days) AS count_handling_days,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY handling_days) AS median_handling_days,
       PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY handling_days) AS p90_handling_days,
       COUNT(transit_days) AS count_transit_days,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY transit_days) AS median_transit_days,
       PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY transit_days) AS p90_transit_days,
       COUNT(delivery_days) AS count_delivery_days,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY delivery_days) AS median_delivery_days,
       PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY delivery_days) AS p90_delivery_days
FROM mart.delivery_sla;

-- count_payment_days, count_handling_days, count_transit_days, count_delivery_days = 96432
-- median_payment_days = 0, median_handling_days = 2, median_transit_days = 7, median_delivery_days = 10
-- p90_payment_days = 2, p90_handling_days = 6, p90_transit_days = 19, p90_delivery_days = 23

SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY estimated_days) AS median_estimated_days,
       PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY estimated_days) AS p90_estimated_days,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY deviation_days) AS median_deviation_days,
       PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY deviation_days) AS p90_deviation_days,
       SUM(is_late::integer) AS count_late_orders,
       ROUND(100.0 * SUM(is_late::integer) / COUNT(*), 2) AS late_percentage
FROM mart.delivery_sla;

-- median_estimated_days = 24, p90_estimated_days = 35
-- median_deviation_days = -12, p90_deviation_days = -2
-- count_late_orders = 6533, late_percentage = 6.77

SELECT ROUND(100.0 * COUNT(*) FILTER (WHERE delivery_days > 10) / COUNT(*), 2) AS percentage_delivery_days_gt_10,
       ROUND(100.0 * COUNT(*) FILTER (WHERE delivery_days > 12) / COUNT(*), 2) AS percentage_delivery_days_gt_12,
       ROUND(100.0 * COUNT(*) FILTER (WHERE delivery_days > 15) / COUNT(*), 2) AS percentage_delivery_days_gt_15,
       ROUND(100.0 * COUNT(*) FILTER (WHERE delivery_days > 18) / COUNT(*), 2) AS percentage_delivery_days_gt_18,
       ROUND(100.0 * COUNT(*) FILTER (WHERE delivery_days > 20) / COUNT(*), 2) AS percentage_delivery_days_gt_20,
       ROUND(100.0 * COUNT(*) FILTER (WHERE delivery_days > 24) / COUNT(*), 2) AS percentage_delivery_days_gt_24
FROM mart.delivery_sla;

-- 10 days = 48.31, 12 days = 37.74, 15 days = 25.37, 18 days = 17.5, 20 days = 13.63, 24 days = 8.46

WITH avg_promise AS (
    SELECT AVG(estimated_days) AS avg_estimated
    FROM mart.delivery_sla
)

SELECT ROUND(ap.avg_estimated, 2) AS avg_estimated,
       ROUND(100.0 * COUNT(*) FILTER (WHERE d.delivery_days > ap.avg_estimated)
                 / COUNT(*), 2) AS percentage_above_avg
FROM mart.delivery_sla AS d
         CROSS JOIN avg_promise AS ap
GROUP BY ap.avg_estimated;

-- average estimated days = 24.37, percentage above average = 8.46