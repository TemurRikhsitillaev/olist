-- Из чего складывается время доставки: платёж, сборка у продавца, перевозка.
-- Решает: куда вообще смотреть — в логистику или в работу продавцов.
SELECT COUNT(payment_days) AS count_payment_days,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY payment_days) AS median_payment_days,
       COUNT(handling_days) AS count_handling_days,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY handling_days) AS median_handling_days,
       COUNT(transit_days) AS count_transit_days,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY transit_days) AS median_transit_days,
       COUNT(delivery_days) AS count_delivery_days,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY delivery_days) AS median_delivery_days
FROM mart.delivery_sla;

-- count_payment_days, count_handling_days, count_transit_days, count_delivery_days = 96432
-- median_payment_days = 0, median_handling_days = 2, median_transit_days = 7, median_delivery_days = 10