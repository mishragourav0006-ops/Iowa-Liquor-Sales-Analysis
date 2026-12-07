# Iowa Liquor Sales 2025: Account, Vendor & Cross-sell Analysis

End-to-end analysis of **3 million real order lines** from Iowa's 2025 liquor sales data, using **PostgreSQL, Python and Power BI**. The goal: answer the questions a sales or commercial team actually asks. Which accounts matter most? Who is growing or shrinking? Which vendors lead? Where is untapped revenue?

![Dashboard](images/dashboard.png)

---

## Key findings

1. **Duplicate rows inflated sales by $90.8M (~18% of the raw total).** About 517K order lines were exact repeats. I spotted them through a suspicious +54% half-year jump, then removed them before any analysis. All numbers below use the clean data (2.49M lines, **$424.8M**).
2. **Revenue is highly concentrated.** The top 20% of stores generate **73%** of sales. The biggest account ($13.7M) is about **72× the average store** and buys more than the bottom 448 stores combined.
3. **The 3 largest accounts all shrank** in the second half of the year (−7.0%, −3.8%, −1.0%), even though the market grew **+9.3%**. These are the first accounts a sales team should review.
4. **Growth outweighs losses:** Growing + New accounts added **+$18.2M** from H1 to H2, while Shrinking + Lost accounts lost **−$8.8M**.
5. **Two vendors dominate.** Diageo (20.3%) and Sazerac (17.7%) hold **38%** of the market, both gained share, and the top 10 vendors make up about **80%** of sales.
6. **Cross-sell potential:** comparing each store's drink mix with a typical (median) store gives a **top-10 call list worth ~$3.5M**, e.g. Sam's Club stores under-buying vodka and Costco stores under-buying liqueurs.

---

## Data quality: the duplicates story

The first growth check showed sales rising **+54% from H1 to H2**, far too high to be real. Investigating showed that the `invoice_id` changed format mid-year, and the same orders appeared twice under different IDs.

- I identified duplicates with a **5-column "fingerprint"** (date, store, item, bottles, sales) instead of the invoice ID.
- Kept one copy of each with `DISTINCT ON` → new table `orders_clean`.
- **Result:** 3,007,599 → 2,490,613 rows; sales $515.6M → **$424.8M**; H1→H2 growth +54% → a realistic **+9.3%**.

**Lesson:** always sanity-check the data before trusting any analysis.

---

## Analysis & charts

### 1. Account concentration (80/20 check)
![Account concentration](images/account_concentration.png)

Stores ranked into 5 equal groups by sales: the top 20% bring **73.0%** of revenue, the bottom 20% just **1.7%**.

### 2. Account health
![Account health](images/account_health.png)

Each store's H1 → H2 growth was compared with the **market's +9.3%**, not with zero:

| Status | Rule | Stores |
|---|---|---|
| Growing | more than 10 pp above market | 533 |
| Stable | within ±10 pp of market | 803 |
| Shrinking | more than 10 pp below market | 723 |
| New | no H1 sales | 118 |
| Lost | no H2 sales | 66 |

Note: "Stable" means *keeping pace with the market*, so Stable stores still grew (+$9.5M in total).

### 3. Vendor market share
![Vendor market share](images/vendor_market_share.png)

- Fifth Generation (Tito's) appeared under two vendor numbers, so I **merged** them. It is the #3 vendor (share 7.42% → 7.26%, −0.16 pp).
- **Proximo** and **Intercontinental** lost share; **Phillips** stopped selling after March.
- **Cedar Ridge**, a local Iowa distillery, was one of the share gainers.

### 4. Seasonality
![Seasonality](images/seasonality.png)

Measured as **sales per ordering day** (index, 100 = average month), because months have different numbers of order days.
- **January is the weakest (83)**; October to December is the peak (December **111**).
- **November** looks low in monthly totals, but only because it had **20 order days** (Thanksgiving). Per order day it is above average (**106**).

### 5. Cross-sell opportunities
![Cross-sell opportunities](images/cross_sell_opportunities.png)

For each active store and drink family, I compared the store's share of spend with the **median store's share**. Where a store is below the median:

`opportunity = (median share − store share) ÷ 100 × store's total sales`

- Top 10 opportunities ≈ **$3.5M**; total theoretical potential ≈ $47M (a ceiling, not a target).
- The list is dominated by large chains (Sam's Club → vodka, Costco → liqueurs), so a **chain-level conversation** could cover several stores at once.

---

## Power BI dashboard

- **Star schema** built from SQL views:
  - Dimensions: `pbi_stores` (one row per store + account status), `pbi_families` (drink families)
  - Facts: `pbi_sales` (sales per store × month × family × vendor), `pbi_cross_sell` (gaps per store × family)
- **DAX measures:** Total Sales, Active Accounts (`CALCULATE` + `DISTINCTCOUNT`), Cross-sell Opportunity, Sales Change
- **Slicers:** drink family and account status, both filtering all relevant visuals through the relationships
- Titles state the finding, with subtitles that explain traps (e.g. the November dip)

---

## Data flow

```
5 CSV files (3.0M rows)
   └─ Python (01_load_data.ipynb) → PostgreSQL table: orders
        └─ SQL: remove duplicates → orders_clean (2.49M rows)
             └─ SQL view: orders_family (drink families, merged vendor IDs)
                  └─ SQL views for Power BI: pbi_stores, pbi_families, pbi_sales, pbi_cross_sell
                       └─ Power BI dashboard (iowa_liquor_dashboard.pbix)
   Python (02_analysis_charts.ipynb) → charts in /images
```

---

## Limitations & next steps

- **Cross-sell uses the median store as the benchmark**, and the median store is small. Large stores can look like they have big gaps. **Next step:** compare stores with similar-size stores.
- **Opportunities are leads to check, not guaranteed sales.** A store may stock little of a family on purpose (e.g. its customer base).
- **One year of data**, split into two halves. A store's H1 → H2 change can include seasonal effects.
- Sales are **what stores paid the state** (Iowa sells spirits to stores through the state system), not what end customers paid.
- Margin analysis was dropped: the state uses a **fixed 1.5× markup**, so margins don't vary between products.

---

## Tools

- **PostgreSQL / pgAdmin:** data cleaning, CTEs, window functions (`NTILE`, `SUM() OVER`), `PERCENTILE_CONT`, views
- **Python (pandas, SQLAlchemy, matplotlib):** loading the data, charts
- **Power BI:** star schema, DAX measures, interactive dashboard

## Repository structure

```
├── 01_load_data.ipynb          # combine 5 CSV parts, load into PostgreSQL
├── 02_analysis_charts.ipynb    # 5 charts + findings
├── sql/
│   ├── 01_overview.sql
│   ├── 02_account_concentration.sql
│   ├── 03_data_quality.sql     # duplicate investigation → orders_clean
│   ├── 04_overview_clean.sql
│   ├── 05_account_health.sql
│   ├── 06_vendor_share.sql
│   ├── 07_seasonality.sql
│   ├── 08_cross_sell.sql
│   └── 09_powerbi_views.sql    # star schema views for Power BI
├── images/                     # charts + dashboard screenshot
└── iowa_liquor_dashboard.pbix  # Power BI file
```

## How to reproduce

1. Download the 2025 Iowa Liquor Sales data from the [Iowa open data portal](https://data.iowa.gov/) and put the CSV files in a `data/` folder.
2. Create a PostgreSQL database called `iowa_liquor`.
3. Run `01_load_data.ipynb` (it asks for your database password; no password is stored in the code).
4. Run the SQL files in order, **01 → 09**.
5. Run `02_analysis_charts.ipynb` for the charts.
6. Open `iowa_liquor_dashboard.pbix` in Power BI Desktop. To refresh it, connect it to your own `iowa_liquor` database.

---

*Author: Gourav · [LinkedIn](https://www.linkedin.com/in/shawnmathewchacko/) · Data: State of Iowa open data (public)*
