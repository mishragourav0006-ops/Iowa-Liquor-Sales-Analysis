-- =====================================================
-- Iowa Liquor Sales 2025: Views for the Power BI dashboard (star schema)
-- Fact: pbi_sales, pbi_cross_sell | Dimensions: pbi_stores, pbi_families
-- =====================================================

-- 1. Dimension: one row per store, with H1/H2 sales and account status
CREATE VIEW pbi_stores AS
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
       COALESCE(h1_sales, 0) AS h1_sales,
       COALESCE(h2_sales, 0) AS h2_sales,
       COALESCE(h2_sales, 0) - COALESCE(h1_sales, 0) AS sales_change,
       CASE
         WHEN h2_sales IS NULL OR h2_sales <= 0 THEN 'Lost'
         WHEN h1_sales IS NULL OR h1_sales <= 0 THEN 'New'
         WHEN 100.0 * (h2_sales / h1_sales - 1) > 9.3 + 10 THEN 'Growing'
         WHEN 100.0 * (h2_sales / h1_sales - 1) < 9.3 - 10 THEN 'Shrinking'
         ELSE 'Stable'
       END AS account_status
FROM store_growth;

SELECT account_status, COUNT(*) FROM pbi_stores GROUP BY account_status;

-- 2. Dimension: list of drink families
CREATE VIEW pbi_families AS
SELECT DISTINCT category_family
FROM orders_family;

SELECT * FROM pbi_families;

-- 3a. Update orders_family: same as before + vendor columns (Fifth Generation 301 -> 982 combined)
CREATE OR REPLACE VIEW orders_family AS
SELECT store_no,
       month,
       sales_dollars,
       CASE
         WHEN category_name ILIKE '%LIQUEUR%' OR category_name ILIKE '%CORDIAL%'
           OR category_name ILIKE '%SCHNAPPS%' OR category_name ILIKE '%TRIPLE SEC%' THEN 'Liqueurs & Schnapps'
         WHEN category_name ILIKE '%WHISK%' OR category_name ILIKE '%BOURBON%'
           OR category_name ILIKE '%SCOTCH%'                                         THEN 'Whiskey'
         WHEN category_name ILIKE '%VODKA%'                                          THEN 'Vodka'
         WHEN category_name ILIKE '%RUM%'                                            THEN 'Rum'
         WHEN category_name ILIKE '%TEQUILA%' OR category_name ILIKE '%MEZCAL%'      THEN 'Tequila & Mezcal'
         WHEN category_name ILIKE '%GIN%'                                            THEN 'Gin'
         WHEN category_name ILIKE '%BRAND%'                                          THEN 'Brandy'
         WHEN category_name ILIKE '%COCKTAIL%'                                       THEN 'Cocktails/RTD'
         ELSE 'Other'
       END AS category_family,
       CASE WHEN vendor_number = 301 THEN 982 ELSE vendor_number END AS vendor_id,
       vendor_name
FROM orders_clean;

-- 3b. Fact: sales per store, month, drink family and vendor (Fifth Generation combined)
CREATE VIEW pbi_sales AS
WITH vendor_names AS (
    SELECT vendor_id,
           CASE WHEN vendor_id = 982 THEN 'FIFTH GENERATION (TITO''S)'
                ELSE MAX(vendor_name)
           END AS vendor_name
    FROM orders_family
    GROUP BY vendor_id
)
SELECT f.store_no,
       f.month,
       f.category_family,
       f.vendor_id,
       v.vendor_name,
       SUM(f.sales_dollars) AS sales
FROM orders_family AS f
JOIN vendor_names AS v
  ON v.vendor_id = f.vendor_id
GROUP BY f.store_no, f.month, f.category_family, f.vendor_id, v.vendor_name;

SELECT COUNT(*) AS num_rows, ROUND(SUM(sales)) AS total_sales FROM pbi_sales;

-- 4. Fact: cross-sell gaps per active store and drink family (below the median share)
CREATE VIEW pbi_cross_sell AS
WITH active_stores AS (
    SELECT store_no,
           SUM(sales_dollars) AS store_total
    FROM orders_family
    GROUP BY store_no
    HAVING SUM(CASE WHEN month >= 7 THEN sales_dollars ELSE 0 END) > 0
),
families AS (
    SELECT DISTINCT category_family
    FROM orders_family
    WHERE category_family <> 'Other'
),
store_family AS (
    SELECT store_no, category_family,
           SUM(sales_dollars) AS family_sales
    FROM orders_family
    GROUP BY store_no, category_family
),
shares AS (
    SELECT a.store_no,
           fam.category_family,
           a.store_total,
           100.0 * COALESCE(sf.family_sales, 0) / NULLIF(a.store_total, 0) AS share_pct
    FROM active_stores AS a
    CROSS JOIN families AS fam
    LEFT JOIN store_family AS sf
           ON sf.store_no = a.store_no
          AND sf.category_family = fam.category_family
),
medians AS (
    SELECT category_family,
           PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY share_pct) AS median_share
    FROM shares
    GROUP BY category_family
)
SELECT s.store_no,
       s.category_family,
       s.store_total,
       ROUND(s.share_pct::numeric, 1)    AS share_pct,
       ROUND(m.median_share::numeric, 1) AS median_share,
       ROUND(((m.median_share - s.share_pct) / 100 * s.store_total)::numeric, 0) AS opportunity
FROM shares AS s
JOIN medians AS m
  ON m.category_family = s.category_family
WHERE s.share_pct < m.median_share;

SELECT c.store_no, s.store_name, c.category_family, c.opportunity
FROM pbi_cross_sell AS c
JOIN pbi_stores AS s ON s.store_no = c.store_no
ORDER BY c.opportunity DESC
LIMIT 10;
