-- =====================================================
-- Iowa Liquor Sales 2025: Seasonality (CLEAN DATA, orders_clean)
-- =====================================================

-- 0. Check: on which weekdays do stores order? (0 = Sunday ... 6 = Saturday)
--    Finding: Mon-Fri are the ordering days (~380K-550K lines each, ~51-53 dates each).
--    Sunday has orders on 50 dates but only ~10% of a weekday's volume (46K lines).
--    Saturday: orders on only 1 date all year (1,285 lines), negligible.
--    Decision: count only Mon-Fri as "order days" when standardising months;
--    Sunday sales are still included in monthly totals.
SELECT EXTRACT(DOW FROM ordered_on) AS weekday,
       COUNT(DISTINCT ordered_on)   AS order_days,
       COUNT(*)                     AS order_lines
FROM orders_clean
GROUP BY weekday
ORDER BY weekday;


-- 1. Monthly sales per weekday order day, and an index vs the average month (100 = average)
WITH monthly AS (
    SELECT month,
           SUM(sales_dollars) AS monthly_sales,
           COUNT(DISTINCT CASE WHEN EXTRACT(DOW FROM ordered_on) BETWEEN 1 AND 5 THEN ordered_on END) AS order_days
    FROM orders_clean
    GROUP BY month
)
SELECT month,
       ROUND(monthly_sales)              AS monthly_sales,
       order_days,
       ROUND(monthly_sales / order_days) AS sales_per_order_day,
       ROUND((100.0 * (monthly_sales / order_days)
             / AVG(monthly_sales / order_days) OVER ())::numeric, 0) AS index_vs_avg
FROM monthly
ORDER BY month;

-- Finding: peak season is Oct-Dec (index 107, 106, 111); December is the busiest month.
-- January is the quietest (83, ~17% below an average month), likely post-holiday effects
-- ("Dry January") and stores still holding December stock.
-- November's TOTAL looks low ($34.7M) because it had only 20 ordering days (incl. Thanksgiving),
-- but per ordering day it is the 3rd busiest month -> totals alone would have misled planning.
-- Implication: plan extra stock, warehouse space, staff and delivery capacity for Oct-Dec;
-- reduce orders and stock in January.