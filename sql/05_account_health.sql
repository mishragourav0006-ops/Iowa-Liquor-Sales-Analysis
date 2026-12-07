-- =====================================================
-- Iowa Liquor Sales 2025: Account health (CLEAN DATA, orders_clean)
-- Compares each store's H2 (Jul-Dec) sales with its H1 (Jan-Jun) sales,
-- benchmarked against overall market growth.
-- =====================================================

-- 1. Market growth from H1 to H2
SELECT ROUND(SUM(CASE WHEN month <= 6 THEN sales_dollars END)) AS h1_sales,
       ROUND(SUM(CASE WHEN month >= 7 THEN sales_dollars END)) AS h2_sales,
       ROUND((100.0 * (SUM(CASE WHEN month >= 7 THEN sales_dollars END)
                     / SUM(CASE WHEN month <= 6 THEN sales_dollars END) - 1))::numeric, 1) AS market_growth_pct
FROM orders_clean;

-- Result: H1 $203.0M, H2 $221.8M, market growth +9.3% (plausible seasonal uplift).
-- This is the benchmark each store's growth is compared against.

-- 2. H1 and H2 sales per store
SELECT store_no,
       MAX(store_name) AS store_name,
       ROUND(SUM(CASE WHEN month <= 6 THEN sales_dollars END)) AS h1_sales,
       ROUND(SUM(CASE WHEN month >= 7 THEN sales_dollars END)) AS h2_sales
FROM orders_clean
GROUP BY store_no
ORDER BY h1_sales DESC NULLS LAST
LIMIT 20;

-- 3. H1, H2 and growth % per store
SELECT store_no,
       MAX(store_name) AS store_name,
       ROUND(SUM(CASE WHEN month <= 6 THEN sales_dollars END)) AS h1_sales,
       ROUND(SUM(CASE WHEN month >= 7 THEN sales_dollars END)) AS h2_sales,
       ROUND((100.0 * (SUM(CASE WHEN month >= 7 THEN sales_dollars END)
                     / SUM(CASE WHEN month <= 6 THEN sales_dollars END) - 1))::numeric, 1) AS growth_pct
FROM orders_clean
GROUP BY store_no
ORDER BY h1_sales DESC NULLS LAST
LIMIT 20;

-- Finding: 10 of the top 20 accounts grew less than the market (+9.3%); 6 shrank.
-- The 3 largest accounts all declined (-7.0%, -3.8%, -1.0%), together ~$33M/year.
-- Observation: Sam's Club stores mostly below market; both Costco stores well above.

-- 4. Account health labels for all stores
WITH store_growth AS (
    SELECT store_no,
           SUM(CASE WHEN month <= 6 THEN sales_dollars END) AS h1_sales,
           SUM(CASE WHEN month >= 7 THEN sales_dollars END) AS h2_sales
    FROM orders_clean
    GROUP BY store_no
),
labelled AS (
    SELECT store_no,
           h1_sales,
           h2_sales,
           CASE
             WHEN h2_sales IS NULL OR h2_sales <= 0 THEN 'Lost'
             WHEN h1_sales IS NULL OR h1_sales <= 0 THEN 'New'
             WHEN 100.0 * (h2_sales / h1_sales - 1) > 9.3 + 10 THEN 'Growing'
             WHEN 100.0 * (h2_sales / h1_sales - 1) < 9.3 - 10 THEN 'Shrinking'
             ELSE 'Stable'
           END AS account_status
    FROM store_growth
)
SELECT account_status,
       COUNT(*) AS num_stores,
       ROUND((100.0 * COUNT(*) / (SELECT COUNT(*) FROM labelled))::numeric, 1) AS pct_of_stores,
       ROUND(SUM(COALESCE(h1_sales, 0))) AS h1_sales,
       ROUND(SUM(COALESCE(h2_sales, 0))) AS h2_sales,
       ROUND(SUM(COALESCE(h2_sales, 0)) - SUM(COALESCE(h1_sales, 0))) AS sales_change
FROM labelled
GROUP BY account_status
ORDER BY num_stores DESC;

-- Finding (benchmark: market growth +9.3%, band +/-10 points):
--   Stable    803 stores (35.8%)  +$9.5M  (in line with the market)
--   Shrinking 723 stores (32.2%)  -$7.4M  (-12% while the market grew 9.3%)
--   Growing   533 stores (23.8%)  +$15.2M (+37%)
--   New       118 stores (5.3%)   +$3.0M
--   Lost       66 stores (2.9%)   -$1.4M
-- Growing + New added $18.2M; Shrinking + Lost cost $8.8M -> business healthy overall.
-- Lost stores were small (avg ~$21.5K in H1) and are more than replaced by New stores.
-- Main risk: the 723 shrinking accounts, which still buy from us and can still be saved,
-- including the 3 largest accounts (-7.0%, -3.8%, -1.0%).
-- Note: the +/-10 point band around market growth is a business choice (rule of thumb).

-- 5. Call list: the 15 shrinking accounts with the largest dollar decline
WITH store_growth AS (
    SELECT store_no,
           MAX(store_name) AS store_name,
           SUM(CASE WHEN month <= 6 THEN sales_dollars END) AS h1_sales,
           SUM(CASE WHEN month >= 7 THEN sales_dollars END) AS h2_sales
    FROM orders_clean
    GROUP BY store_no
)
SELECT store_no,
       store_name,
       ROUND(h1_sales)            AS h1_sales,
       ROUND(h2_sales)            AS h2_sales,
       ROUND(h2_sales - h1_sales) AS sales_change,
       ROUND((100.0 * (h2_sales / h1_sales - 1))::numeric, 1) AS growth_pct
FROM store_growth
WHERE h1_sales > 0
  AND h2_sales > 0
  AND 100.0 * (h2_sales / h1_sales - 1) < 9.3 - 10
ORDER BY sales_change ASC
LIMIT 15;
-- Finding: the 15 largest declines together lost ~$2.0M (~27% of the $7.4M shrinking loss).
-- Two types: (1) big accounts slipping gradually (-4% to -11%), e.g. Hy-Vee #3/BDI -$496K,
-- Central City 2 -$257K, two Sam's Clubs -> relationship/retention calls;
-- (2) small stores collapsing (-50% to -99%), e.g. Liquor Locker -97%, Le Claire Grocery -99%
-- -> "silent churn", near-lost accounts to check urgently.
-- Note: Iowa stores must buy from the state, so declines reflect the stores' own business,
-- not switching to a competitor.