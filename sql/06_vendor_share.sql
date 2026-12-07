-- =====================================================
-- Iowa Liquor Sales 2025: Vendor share (CLEAN DATA, orders_clean)
-- Question: which vendors (producers) dominate, and which gained or lost share H1 -> H2?
-- Benchmark: market growth H1 -> H2 = +9.3%. Share change is measured in percentage points (pp).
-- =====================================================


-- 1. Top 10 vendors by total sales and market share
--    Finding: top 10 vendors (4.3% of 234) = 77% of sales -> even more concentrated than 80/20.
--    Top 2 (Diageo 20.3%, Sazerac 17.7%) = 38% of all sales: critical partners and a dependency risk.
--    Note: sorted by total_sales (exact value), not the rounded share, to avoid ties.
SELECT vendor_number,
       MAX(vendor_name)          AS vendor_name,
       ROUND(SUM(sales_dollars)) AS total_sales,
       ROUND((100.0 * SUM(sales_dollars) / (SELECT SUM(sales_dollars) FROM orders_clean))::numeric, 1) AS market_share_pct
FROM orders_clean
GROUP BY vendor_number
ORDER BY total_sales DESC
LIMIT 10;

-- Correction: query 1 groups by raw vendor_number, so Fifth Generation (Tito's) is split into
-- 301 ($12.3M, Jan-May) and 982 ($18.9M, Jun-Dec). Combined ($31.2M, 7.3%) it ranks #3, and
-- the top 10 vendors hold ~80% of sales (not 77%). Top 2 (Diageo + Sazerac) unchanged at 38%.
-- The vendor chart in Python uses the combined version.


-- 1b. Top 10 vendors with Fifth Generation combined (301 -> 982): used for the vendor chart
--     Finding: Diageo 20.3%, Sazerac 17.7%, Fifth Generation (combined) ~7.3% (#3);
--     top 10 = ~80% of sales.
SELECT CASE WHEN vendor_number = 301 THEN 982 ELSE vendor_number END AS vendor_id,
       MAX(vendor_name)          AS vendor_name,
       ROUND(SUM(sales_dollars)) AS total_sales,
       ROUND((100.0 * SUM(sales_dollars) / (SELECT SUM(sales_dollars) FROM orders_clean))::numeric, 1) AS market_share_pct
FROM orders_clean
GROUP BY CASE WHEN vendor_number = 301 THEN 982 ELSE vendor_number END
ORDER BY total_sales DESC
LIMIT 10;


-- 2. Share GAINERS H1 -> H2 (raw vendor numbers, before correction)
--    Finding: "FIFTH GENERATION DISTILLED SPIRITS, INC." (Tito's) appeared to jump 1.38% -> 7.26%
--    (+5.88 pp). Far too large to be real growth for an established brand -> investigated below.
WITH vendor_halves AS (
    SELECT vendor_number,
           MAX(vendor_name) AS vendor_name,
           SUM(CASE WHEN month <= 6 THEN sales_dollars ELSE 0 END) AS h1_sales,
           SUM(CASE WHEN month >= 7 THEN sales_dollars ELSE 0 END) AS h2_sales
    FROM orders_clean
    GROUP BY vendor_number
),
shares AS (
    SELECT vendor_number,
           vendor_name,
           h1_sales,
           h2_sales,
           100.0 * h1_sales / SUM(h1_sales) OVER () AS share_h1,
           100.0 * h2_sales / SUM(h2_sales) OVER () AS share_h2
    FROM vendor_halves
)
SELECT vendor_name,
       ROUND(share_h1::numeric, 2)              AS share_h1_pct,
       ROUND(share_h2::numeric, 2)              AS share_h2_pct,
       ROUND((share_h2 - share_h1)::numeric, 2) AS share_change_pp,
       ROUND(h2_sales - h1_sales)               AS sales_change
FROM shares
ORDER BY share_change_pp DESC
LIMIT 10;


-- 3. Share LOSERS H1 -> H2 (raw vendor numbers, before correction)
--    Finding: "FIFTH GENERATION INC" dropped 6.04% -> 0.00% (-6.04 pp), mirroring the jump in query 2.
--    Phillips Beverage also dropped to 0.00% (-0.40 pp).
WITH vendor_halves AS (
    SELECT vendor_number,
           MAX(vendor_name) AS vendor_name,
           SUM(CASE WHEN month <= 6 THEN sales_dollars ELSE 0 END) AS h1_sales,
           SUM(CASE WHEN month >= 7 THEN sales_dollars ELSE 0 END) AS h2_sales
    FROM orders_clean
    GROUP BY vendor_number
),
shares AS (
    SELECT vendor_number,
           vendor_name,
           h1_sales,
           h2_sales,
           100.0 * h1_sales / SUM(h1_sales) OVER () AS share_h1,
           100.0 * h2_sales / SUM(h2_sales) OVER () AS share_h2
    FROM vendor_halves
)
SELECT vendor_name,
       ROUND(share_h1::numeric, 2)              AS share_h1_pct,
       ROUND(share_h2::numeric, 2)              AS share_h2_pct,
       ROUND((share_h2 - share_h1)::numeric, 2) AS share_change_pp,
       ROUND(h2_sales - h1_sales)               AS sales_change
FROM shares
ORDER BY share_change_pp ASC
LIMIT 10;


-- 4. Check Fifth Generation and Phillips: when was each vendor number active?
--    Finding: Fifth Generation was RELABELLED mid-year: vendor 301 "FIFTH GENERATION INC"
--    (1 Jan - 30 May) became vendor 982 "FIFTH GENERATION DISTILLED SPIRITS, INC." (from 1 Jun),
--    with no gap or overlap -> same company, consistent with the mid-2025 data system change.
--    Phillips Beverage ($0.8M) stopped appearing after 31 Mar 2025: possibly discontinued or acquired.
SELECT vendor_number,
       vendor_name,
       MIN(ordered_on)           AS first_order,
       MAX(ordered_on)           AS last_order,
       ROUND(SUM(sales_dollars)) AS sales
FROM orders_clean
WHERE vendor_name ILIKE '%FIFTH GENERATION%'
   OR vendor_name ILIKE '%PHILLIPS%'
GROUP BY vendor_number, vendor_name
ORDER BY vendor_name, first_order;


-- 5. General check: all vendors (> $100K sales) NOT active for the whole year
--    Finding: only 4 vendors: both Fifth Generation numbers, Phillips Beverage and
--    American Spirits Exchange (started 4 Apr, $107K). Only Fifth Generation is a clear relabelling.
--    American Spirits Exchange started right after Phillips stopped, but its sales are far smaller
--    ($107K in 9 months vs Phillips' $821K in 3 months), so it does not look like a continuation.
WITH vendor_dates AS (
    SELECT vendor_number,
           MAX(vendor_name)          AS vendor_name,
           MIN(ordered_on)           AS first_order,
           MAX(ordered_on)           AS last_order,
           ROUND(SUM(sales_dollars)) AS sales
    FROM orders_clean
    GROUP BY vendor_number
)
SELECT *
FROM vendor_dates
WHERE (last_order < '2025-10-01' OR first_order > '2025-03-31')
  AND sales > 100000
ORDER BY sales DESC;


-- 6. Real share GAINERS (Fifth Generation's numbers 301 and 982 combined)
--    Finding: top real gainers are Diageo (19.85% -> 20.73%, +0.88 pp, +$5.7M) and
--    Sazerac (17.51% -> 17.86%, +0.35 pp, +$4.1M) -> the two largest vendors (~38% of sales)
--    are getting bigger: rising concentration, more negotiating power for them,
--    higher dependency risk for Iowa. Other gainers: USDP (+0.38 pp), Brown-Forman (+0.20 pp).
--    Small notable gainer: Cedar Ridge, a local Iowa distillery (0.70% -> 0.83%; location verified externally).
WITH vendor_halves AS (
    SELECT CASE WHEN vendor_number = 301 THEN 982 ELSE vendor_number END AS vendor_id,
           MAX(vendor_name) AS vendor_name,
           SUM(CASE WHEN month <= 6 THEN sales_dollars ELSE 0 END) AS h1_sales,
           SUM(CASE WHEN month >= 7 THEN sales_dollars ELSE 0 END) AS h2_sales
    FROM orders_clean
    GROUP BY CASE WHEN vendor_number = 301 THEN 982 ELSE vendor_number END
),
shares AS (
    SELECT vendor_id,
           vendor_name,
           h1_sales,
           h2_sales,
           100.0 * h1_sales / SUM(h1_sales) OVER () AS share_h1,
           100.0 * h2_sales / SUM(h2_sales) OVER () AS share_h2
    FROM vendor_halves
)
SELECT vendor_name,
       ROUND(share_h1::numeric, 2)              AS share_h1_pct,
       ROUND(share_h2::numeric, 2)              AS share_h2_pct,
       ROUND((share_h2 - share_h1)::numeric, 2) AS share_change_pp,
       ROUND(h2_sales - h1_sales)               AS sales_change
FROM shares
ORDER BY share_change_pp DESC
LIMIT 10;


-- 7. Real share LOSERS (Fifth Generation combined)
--    Finding: most "losers" still GREW sales, just slower than the market (+9.3%):
--      Pernod Ricard -0.24 pp (+$0.6M), Bacardi -0.24 pp (+$0.3M), Jim Beam -0.13 pp (+$1.0M),
--      Fifth Generation/Tito's 7.42% -> 7.26% (-0.16 pp, +$1.05M): NOT the big winner query 2 suggested.
--    Real decliners (lost share AND dollars): Proximo -0.34 pp (-$76K),
--      Intercontinental Packaging/Prestige -0.08 pp (-$65K).
--    Phillips Beverage exited after March (-0.40 pp, -$0.8M).
--    Overall: the two giants gain share while most other large vendors lose a little.
WITH vendor_halves AS (
    SELECT CASE WHEN vendor_number = 301 THEN 982 ELSE vendor_number END AS vendor_id,
           MAX(vendor_name) AS vendor_name,
           SUM(CASE WHEN month <= 6 THEN sales_dollars ELSE 0 END) AS h1_sales,
           SUM(CASE WHEN month >= 7 THEN sales_dollars ELSE 0 END) AS h2_sales
    FROM orders_clean
    GROUP BY CASE WHEN vendor_number = 301 THEN 982 ELSE vendor_number END
),
shares AS (
    SELECT vendor_id,
           vendor_name,
           h1_sales,
           h2_sales,
           100.0 * h1_sales / SUM(h1_sales) OVER () AS share_h1,
           100.0 * h2_sales / SUM(h2_sales) OVER () AS share_h2
    FROM vendor_halves
)
SELECT vendor_name,
       ROUND(share_h1::numeric, 2)              AS share_h1_pct,
       ROUND(share_h2::numeric, 2)              AS share_h2_pct,
       ROUND((share_h2 - share_h1)::numeric, 2) AS share_change_pp,
       ROUND(h2_sales - h1_sales)               AS sales_change
FROM shares
ORDER BY share_change_pp ASC
LIMIT 10;