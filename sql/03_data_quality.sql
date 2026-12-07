-- =====================================================
-- Iowa Liquor Sales 2025: Data quality investigation
-- Started as the account health analysis (H1 vs H2 comparison).
-- A suspicious +54% "market growth" led to a data quality check,
-- which uncovered ~517K duplicate rows. All queries below run on the
-- ORIGINAL table (orders); all later analysis uses orders_clean.
-- =====================================================


-- 1. Monthly order lines and sales (original data)
--    Finding: Jan-Jul ~$31-40M per month; Aug-Oct jump to $57-70M; Nov-Dec back to $35-42M
SELECT month,
       COUNT(*)                  AS order_lines,
       ROUND(SUM(sales_dollars)) AS monthly_sales
FROM orders
GROUP BY month
ORDER BY month;


-- 2. "Market growth" from H1 (Jan-Jun) to H2 (Jul-Dec), the planned benchmark for account health
--    Finding: +54%, far too large to be seasonality (US holiday peak is Nov-Dec, but Nov was one
--    of the lowest months). This triggered the data quality investigation.
SELECT ROUND(SUM(CASE WHEN month <= 6 THEN sales_dollars END)) AS h1_sales,
       ROUND(SUM(CASE WHEN month >= 7 THEN sales_dollars END)) AS h2_sales,
       ROUND((100.0 * (SUM(CASE WHEN month >= 7 THEN sales_dollars END)
                     / SUM(CASE WHEN month <= 6 THEN sales_dollars END) - 1))::numeric, 1) AS market_growth_pct
FROM orders;


-- 3. Active stores per month: is H1 missing stores?
--    Finding: ~1,930-2,000 active stores in EVERY month, so H1 is complete.
--    But in Aug-Sep, order lines and sales almost doubled with the same number of stores -> suspicious
SELECT month,
       COUNT(DISTINCT store_no)   AS active_stores,
       COUNT(*)                   AS order_lines,
       ROUND(SUM(sales_dollars))  AS monthly_sales
FROM orders
GROUP BY month
ORDER BY month;


-- 4. Duplicate check on invoice_id alone
--    Finding: Jan-Jun 0 repeats. From ~Sep, ~300K rows share only ~10K invoice IDs.
--    Interpretation: invoice_id changed meaning mid-2025 (one ID per order line -> one ID per
--    whole invoice). Together with cost/retail prices appearing only from July, this suggests
--    a data system change mid-year. invoice_id alone can no longer detect duplicates.
SELECT month,
       COUNT(*)                            AS order_lines,
       COUNT(DISTINCT invoice_id)          AS unique_invoice_ids,
       COUNT(*) - COUNT(DISTINCT invoice_id) AS duplicate_lines
FROM orders
GROUP BY month
ORDER BY month;


-- 5. Exact duplicate check on a 5-column "fingerprint"
--    (invoice_id, store_no, item_no, sales_bottles, sales_dollars)
--    Finding: Jan-Jun 0 | Jul 21,638 | Aug 204,260 (exactly half) | Sep 206,166 (about half)
--             | Oct 84,920 | Nov 0 | Dec 2
--    Interpretation: orders from mid-July to mid-October were recorded twice, most likely
--    because two of the 5 downloaded file parts overlapped. Clean months have zero identical
--    rows, so identical rows are copies, not real orders, and are safe to remove.
SELECT month,
       COUNT(*) AS order_lines,
       COUNT(DISTINCT (invoice_id, store_no, item_no, sales_bottles, sales_dollars)) AS unique_rows,
       COUNT(*) - COUNT(DISTINCT (invoice_id, store_no, item_no, sales_bottles, sales_dollars)) AS exact_duplicates
FROM orders
GROUP BY month
ORDER BY month;


-- 6. Create a clean table, keeping one row per fingerprint
--    (the original orders table is kept unchanged as a backup)
CREATE TABLE orders_clean AS
SELECT DISTINCT ON (invoice_id, store_no, item_no, sales_bottles, sales_dollars) *
FROM orders;


-- 7. Verify the clean table
--    Result: 2,490,613 rows = 3,007,599 - 516,986 duplicates removed (~17% of the original data)
--    Consequence: the overview ($515.6M) and the 80/20 test in files 01-02 were based on
--    partly duplicated data and are re-run on orders_clean in the next file.
SELECT COUNT(*) FROM orders_clean;