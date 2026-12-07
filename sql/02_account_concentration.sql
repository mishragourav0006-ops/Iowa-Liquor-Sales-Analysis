
SELECT store_no,
       MAX(store_name)           AS store_name,
       ROUND(SUM(sales_dollars)) AS total_sales
FROM orders
GROUP BY store_no
ORDER BY total_sales DESC
LIMIT 10;

-- Top 10 accounts by 2025 purchases
-- Finding: top store $16.4M (~70x the average of ~$230K); several top accounts look like distributors

-- 80/20 test, step 1: assign each store to one of 5 equal groups by sales rank

WITH store_sales AS (
    SELECT store_no,
           SUM(sales_dollars) AS total_sales
    FROM orders
    GROUP BY store_no
)
SELECT store_no,
       ROUND(total_sales) AS total_sales,
       NTILE(5) OVER (ORDER BY total_sales DESC) AS sales_group
FROM store_sales
ORDER BY total_sales DESC
LIMIT 20;

-- 80/20 test, step 2: share of total sales per group
WITH store_sales AS (
    SELECT store_no,
           SUM(sales_dollars) AS total_sales
    FROM orders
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

-- Finding: top 20% of accounts (449 stores) = 73.1% of sales; top 40% = 86.8%;
-- bottom 40% = only 6.1%. The largest single account (~$16.4M) buys about 2x the
-- smallest 448 stores combined (~$8.5M). 80/20 rule broadly holds.
-- Recommendation: dedicated account management for groups 1-2; low-cost service for groups 4-5.
-- Caveat: some top accounts appear to be distributors, which inflates concentration.