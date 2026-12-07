-- =====================================================
-- Iowa Liquor Sales 2025: Overview and account concentration (CLEAN DATA)
-- All analysis from here on uses orders_clean (2,490,613 rows).
-- Reason: ~517K duplicate rows (mid-July to mid-October) were found and removed;
-- see 03_data_quality.sql. Files 01-02 were based on the original, partly duplicated data.
-- =====================================================


-- 1. Headline numbers (clean data)
SELECT COUNT(*)                    AS total_orders,
       COUNT(DISTINCT store_no)    AS num_stores,
       COUNT(DISTINCT vendor_name) AS num_vendors,
       ROUND(SUM(sales_dollars))   AS total_sales_usd
FROM orders_clean;

-- Result: 2,490,613 order lines, 2,243 stores, 234 vendors, $424.8M total sales
-- (duplicates had inflated sales by ~$90.8M / 18%; average account ~$189K per year)

-- 2. 80/20 test (clean data): share of total sales per group of 20% of stores
WITH store_sales AS (
    SELECT store_no,
           SUM(sales_dollars) AS total_sales
    FROM orders_clean
    GROUP BY store_no
),
grouped AS (
    SELECT store_no,
           total_sales,
           NTILE(5) OVER (ORDER BY total_sales DESC) AS sales_group
    FROM store_sales
)
SELECT sales_group,
       COUNT(*)                AS num_stores,
       ROUND(SUM(total_sales)) AS group_sales,
       ROUND((100.0 * SUM(total_sales) / (SELECT SUM(total_sales) FROM store_sales))::numeric, 1) AS pct_of_total_sales
FROM grouped
GROUP BY sales_group
ORDER BY sales_group;

-- Finding (clean data): top 20% of accounts (449 stores) = 73.0% of sales ($310.0M);
-- top 40% = 86.7%; bottom 40% = 6.1%. Same pattern as before cleaning:
-- duplicates inflated all stores roughly equally, so shares were unaffected.

-- 3. Top 10 accounts (clean data)
SELECT store_no,
       MAX(store_name)           AS store_name,
       ROUND(SUM(sales_dollars)) AS total_sales
FROM orders_clean
GROUP BY store_no
ORDER BY total_sales DESC
LIMIT 10;

-- Finding (clean data): top account $13.7M (~72x the average ~$189K) and ~1.9x the
-- smallest 448 stores combined ($7.1M). Same top 10 as before cleaning.
-- Several top accounts look like distributors (e.g. BENZ DISTRIBUTING, HY-VEE / BDI).

