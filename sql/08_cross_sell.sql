-- =====================================================
-- Iowa Liquor Sales 2025: Cross-sell opportunities (CLEAN DATA, orders_clean)
-- Question: which active stores buy much less of a drink family than a typical store,
-- and how many extra dollars could that be worth?
-- Method: group 48 detailed categories into 9 drink families -> each store's share per family
-- -> compare with the typical (MEDIAN) store -> gap x store total = dollar opportunity.
-- =====================================================


-- 1. All detailed categories: total sales and number of stores buying each
--    Finding: 48 detailed categories; largest are American Vodkas ($64.9M), Canadian Whiskies ($45.8M),
--    Straight Bourbon ($40.0M). Several near-duplicate names exist (e.g. "CORDIALS & LIQUEUR" vs
--    "CORDIALS & LIQUEURS", "DISTILLED SPIRIT" vs "SPIRITS SPECIALTY"), likely from the mid-2025
--    data system change. Grouping into broad families fixes this.
SELECT category_name,
       ROUND(SUM(sales_dollars))  AS total_sales,
       COUNT(DISTINCT store_no)   AS num_stores
FROM orders_clean
GROUP BY category_name
ORDER BY total_sales DESC;


-- 2. First attempt: group detailed categories into 8 drink families
--    Rule order matters: CASE WHEN stops at the first match, so LIQUEUR comes first
--    (otherwise "WHISKEY LIQUEUR" would be counted as Whiskey). '%WHISK%' catches WHISKEY and WHISKIES.
--    Finding: "Other" was $30.9M (7.3% of sales), too large to ignore -> investigated in query 3.
SELECT CASE
         WHEN category_name ILIKE '%LIQUEUR%'
           OR category_name ILIKE '%CORDIAL%'
           OR category_name ILIKE '%SCHNAPPS%'
           OR category_name ILIKE '%TRIPLE SEC%'  THEN 'Liqueurs & Schnapps'
         WHEN category_name ILIKE '%WHISK%'
           OR category_name ILIKE '%BOURBON%'
           OR category_name ILIKE '%SCOTCH%'      THEN 'Whiskey'
         WHEN category_name ILIKE '%VODKA%'       THEN 'Vodka'
         WHEN category_name ILIKE '%RUM%'         THEN 'Rum'
         WHEN category_name ILIKE '%TEQUILA%'
           OR category_name ILIKE '%MEZCAL%'      THEN 'Tequila & Mezcal'
         WHEN category_name ILIKE '%GIN%'         THEN 'Gin'
         WHEN category_name ILIKE '%BRAND%'       THEN 'Brandy'
         ELSE 'Other'
       END AS category_family,
       ROUND(SUM(sales_dollars))  AS total_sales,
       COUNT(DISTINCT store_no)   AS num_stores
FROM orders_clean
GROUP BY category_family
ORDER BY total_sales DESC;


-- 3. What is inside "Other"?
--    Finding: Temporary & Specialty Packages ($14.0M, likely gift sets/limited editions with any drink
--    inside -> not assignable), Cocktails/RTD ($9.2M, ready-to-drink -> a real family of its own),
--    plus small neutral grain / specialty / special order items.
--    Decision: add a Cocktails/RTD family; the rest stays in "Other" and is excluded from cross-sell.
WITH families AS (
    SELECT category_name,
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
             ELSE 'Other'
           END AS category_family
    FROM orders_clean
)
SELECT category_name,
       ROUND(SUM(sales_dollars)) AS total_sales
FROM families
WHERE category_family = 'Other'
GROUP BY category_name
ORDER BY total_sales DESC;


-- 4. Final drink families (9, incl. Cocktails/RTD): sales, share of sales, number of stores
--    Finding: Whiskey 32.0%, Vodka 21.5%, Liqueurs & Schnapps 15.9% (~69% together),
--    Tequila & Mezcal 10.4%, Rum 8.0%, Other 5.1% (mostly gift packs/specialty, not assignable),
--    Brandy 2.9%, Cocktails/RTD 2.2%, Gin 2.1%.
--    Gin is bought by only 1,485 stores (~66%) and Cocktails/RTD by 1,808 -> possible cross-sell gaps.
SELECT CASE
         WHEN category_name ILIKE '%LIQUEUR%'
           OR category_name ILIKE '%CORDIAL%'
           OR category_name ILIKE '%SCHNAPPS%'
           OR category_name ILIKE '%TRIPLE SEC%'  THEN 'Liqueurs & Schnapps'
         WHEN category_name ILIKE '%WHISK%'
           OR category_name ILIKE '%BOURBON%'
           OR category_name ILIKE '%SCOTCH%'      THEN 'Whiskey'
         WHEN category_name ILIKE '%VODKA%'       THEN 'Vodka'
         WHEN category_name ILIKE '%RUM%'         THEN 'Rum'
         WHEN category_name ILIKE '%TEQUILA%'
           OR category_name ILIKE '%MEZCAL%'      THEN 'Tequila & Mezcal'
         WHEN category_name ILIKE '%GIN%'         THEN 'Gin'
         WHEN category_name ILIKE '%BRAND%'       THEN 'Brandy'
         WHEN category_name ILIKE '%COCKTAIL%'    THEN 'Cocktails/RTD'
         ELSE 'Other'
       END AS category_family,
       ROUND(SUM(sales_dollars))  AS total_sales,
       ROUND((100.0 * SUM(sales_dollars) / (SELECT SUM(sales_dollars) FROM orders_clean))::numeric, 1) AS pct_of_sales,
       COUNT(DISTINCT store_no)   AS num_stores
FROM orders_clean
GROUP BY category_family
ORDER BY total_sales DESC;


-- 5. Save every order line with its drink family as a VIEW, so later queries stay short.
--    NOTE: already created. Do not run again (it would fail with "relation already exists").
CREATE VIEW orders_family AS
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
       END AS category_family
FROM orders_clean;

-- Check the view
SELECT * FROM orders_family LIMIT 5;


-- 6. Check: negative sales (returns/credits)
--    Finding: 2,400 rows (~0.1%) have negative sales, totalling -$350K (~0.08% of sales).
--    Negligible; kept in, so all figures are NET sales.
SELECT COUNT(*)                  AS negative_rows,
       ROUND(SUM(sales_dollars)) AS negative_sales
FROM orders_clean
WHERE sales_dollars < 0;


-- 7. Active stores and their total sales (lost accounts = no H2 sales, excluded)
--    Finding: 2,177 active stores (2,243 - 66 lost). Largest: Hy-Vee #3/BDI ($13.7M), Central City 2 ($13.2M).
SELECT store_no,
       ROUND(SUM(sales_dollars)) AS store_total
FROM orders_family
GROUP BY store_no
HAVING SUM(CASE WHEN month >= 7 THEN sales_dollars ELSE 0 END) > 0
ORDER BY store_total DESC
LIMIT 5;


-- 8. Family shares for ONE store (Hy-Vee #3, 2633), incl. families never bought = 0%
--    LEFT JOIN keeps all 8 families even where the store bought nothing; COALESCE turns empty into 0.
--    Finding: Hy-Vee #3 is tequila-heavy (17.7% vs 10.4% overall) and buys very few Cocktails/RTD
--    (0.2% vs 2.2% overall). Note: compared with the overall mix here; the analysis below uses
--    the typical (median) store as the benchmark instead.
WITH store_total AS (
    SELECT store_no,
           SUM(sales_dollars) AS total
    FROM orders_family
    WHERE store_no = 2633
    GROUP BY store_no
),
family_list AS (
    SELECT DISTINCT category_family
    FROM orders_family
    WHERE category_family <> 'Other'
),
store_family AS (
    SELECT category_family,
           SUM(sales_dollars) AS family_sales
    FROM orders_family
    WHERE store_no = 2633
    GROUP BY category_family
)
SELECT f.category_family,
       ROUND(COALESCE(s.family_sales, 0)) AS family_sales,
       ROUND((100.0 * COALESCE(s.family_sales, 0) / (SELECT total FROM store_total))::numeric, 1) AS family_share_pct
FROM family_list AS f
LEFT JOIN store_family AS s
       ON s.category_family = f.category_family
ORDER BY family_share_pct DESC;


-- 9. Typical store mix: MEDIAN family share across all active stores
--    CROSS JOIN gives every active store x every family (8 rows per store), so zero shares are included.
--    Finding (2,177 active stores): Whiskey 31.2%, Vodka 22.7%, Liqueurs & Schnapps 18.3%, Rum 6.5%,
--    Tequila & Mezcal 5.5%, Brandy 1.3%, Cocktails/RTD 0.8%, Gin 0.5%.
--    Tequila: 10.4% of all dollars but only 5.5% for a typical store -> a few big stores buy a lot.
--    Liqueurs: higher for a typical store (18.3%) than overall (15.9%) -> relatively more in smaller stores.
--    The median (not the dollar-weighted overall mix) is used as the cross-sell benchmark, because the
--    overall mix is dominated by a few very large accounts.
WITH store_totals AS (
    SELECT store_no,
           SUM(sales_dollars) AS store_total
    FROM orders_family
    GROUP BY store_no
    HAVING SUM(CASE WHEN month >= 7 THEN sales_dollars ELSE 0 END) > 0
),
family_list AS (
    SELECT DISTINCT category_family
    FROM orders_family
    WHERE category_family <> 'Other'
),
store_family AS (
    SELECT store_no,
           category_family,
           SUM(sales_dollars) AS family_sales
    FROM orders_family
    GROUP BY store_no, category_family
),
shares AS (
    SELECT t.store_no,
           f.category_family,
           100.0 * COALESCE(s.family_sales, 0) / t.store_total AS family_share
    FROM store_totals AS t
    CROSS JOIN family_list AS f
    LEFT JOIN store_family AS s
           ON s.store_no = t.store_no
          AND s.category_family = f.category_family
)
SELECT category_family,
       ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY family_share))::numeric, 1) AS median_share_pct,
       COUNT(*) AS num_stores
FROM shares
GROUP BY category_family
ORDER BY median_share_pct DESC;


-- 10. Cross-sell opportunity list: biggest gaps vs the typical (median) store, in dollars
--     opportunity = (typical share - store share) / 100 x store total, only where the store is below typical.
--     Finding: top 15 opportunities total ~$4.6M, all in large accounts (a small % gap x a large store
--     total = many dollars). Largest: Central City 2 whiskey (~$588K), Wall to Wall liqueurs (~$466K),
--     Costco #788 liqueurs (~$373K). Hy-Vee #3 cocktails gap vs typical store: ~$82K (vs ~$274K when
--     compared with the overall mix -> the benchmark changes the answer).
--     Chain patterns: Sam's Club stores (3420, 3385, 3354) under-buy VODKA vs typical (11-14% vs 22.7%);
--     Costco stores (3814, 4677) under-buy LIQUEURS & SCHNAPPS (~8% vs 18.3%) -> chain-level conversations.
--     Limitation: the typical (median) store is small; big stores such as warehouse clubs may have a
--     structurally different mix. Next step: benchmark each store against similar-sized stores.
WITH store_totals AS (
    SELECT store_no,
           SUM(sales_dollars) AS store_total
    FROM orders_family
    GROUP BY store_no
    HAVING SUM(CASE WHEN month >= 7 THEN sales_dollars ELSE 0 END) > 0
),
family_list AS (
    SELECT DISTINCT category_family
    FROM orders_family
    WHERE category_family <> 'Other'
),
store_family AS (
    SELECT store_no,
           category_family,
           SUM(sales_dollars) AS family_sales
    FROM orders_family
    GROUP BY store_no, category_family
),
shares AS (
    SELECT t.store_no,
           t.store_total,
           f.category_family,
           100.0 * COALESCE(s.family_sales, 0) / t.store_total AS family_share
    FROM store_totals AS t
    CROSS JOIN family_list AS f
    LEFT JOIN store_family AS s
           ON s.store_no = t.store_no
          AND s.category_family = f.category_family
),
typical AS (
    SELECT category_family,
           PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY family_share) AS median_share
    FROM shares
    GROUP BY category_family
)
SELECT s.store_no,
       s.category_family,
       ROUND(s.family_share::numeric, 1)  AS store_share_pct,
       ROUND(t.median_share::numeric, 1)  AS typical_share_pct,
       ROUND((t.median_share - s.family_share) / 100 * s.store_total) AS opportunity_usd
FROM shares AS s
JOIN typical AS t
  ON t.category_family = s.category_family
WHERE s.family_share < t.median_share
ORDER BY opportunity_usd DESC
LIMIT 15;