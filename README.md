# E-commerce Sales and Customer Analysis (SQL + Dashboard)

**Goal:** Find where a Brazilian online marketplace makes money and what hurts customer satisfaction, using SQL on 96,478 delivered orders.

**Data:** [Olist Brazilian E-commerce dataset (Kaggle)](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce), Sep 2016 to Oct 2018. Amounts are in BRL.

**Tools:** SQL (joins, CTEs, window functions), Python (pandas loader), HTML dashboard (Power BI steps below).

## Business questions

1. How are revenue and orders trending month over month?
2. Which categories and states drive revenue?
3. Does late delivery hurt review scores?
4. How many customers come back to buy again?
5. Who are the top sellers?

## Key findings

- **Late delivery hurts reviews badly.** On-time orders average 4.29 stars (9.2% bad reviews); orders 1-7 days late average 3.18 (36.0% bad); 8+ days late average 1.73 (78.3% bad).
- **Retention is weak.** Only 3.0% of customers (2,801 of 93,358) bought more than once.
- **Revenue is spread out.** The top 3 of 74 categories (health_beauty, watches_gifts, bed_bath_table) make up 25.8% of revenue; the top 10 make up 62.4%.
- **Geography is concentrated.** Sao Paulo (SP) brings 38.3% of revenue.
- **Seasonality.** November 2017 was the peak (987,765 BRL, +52.4% vs October).
- **Payments.** Credit card is 78.5% of payment value, boleto 18.0%.

## Recommendations

1. Tighten delivery promises and fix slow routes: late orders are where satisfaction is lost.
2. Launch post-purchase offers and loyalty perks to lift the 3% repeat rate.
3. Plan inventory and delivery capacity before the November peak.
4. Improve logistics outside SP to grow the other states.

## Project structure

| File | Purpose |
|---|---|
| `queries.sql` | 13 analysis queries (KPIs, MoM growth with `LAG`, category share with `SUM() OVER()`, delivery vs review, repeat customers with a CTE, top sellers with `DENSE_RANK`, state delivery performance, payments, weekday pattern, review distribution) |
| `run_queries.py` | Loads the CSVs into SQLite, runs all queries, saves `results.json` |
| `build_dashboard.py`, `dashboard_template.html` | Build `dashboard.html` from the results (all insights are computed from the data) |
| `dashboard.html` | Open in any browser |
| `data/` | Olist CSVs, renamed (`olist_orders_dataset.csv` -> `orders.csv`, etc.); `products.csv` has English category names merged in |
| `generate_data.py`, `data_synthetic/` | Optional demo data in the same format, only for testing |

## How to run

```
pip install pandas
python run_queries.py
python build_dashboard.py

```

## Data notes (good to mention in interviews)

- Monthly trend uses only full months (Jan 2017 to Aug 2018); the data is sparse before and after.
- A few orders have more than one review, so reviews are averaged per order before joining; otherwise revenue would be double counted.
- Payments have several rows per order (installments, vouchers), so payment mix is shown by value, not row count.
- Only `delivered` orders are used for revenue.

## Power BI version (for your resume)

1. Power BI Desktop > Get Data > Text/CSV > load all 7 tables.
2. Model view: link orders to customers, order_items, order_reviews, order_payments; order_items to products and sellers.
3. Build: KPI cards, line chart (monthly revenue), bar charts (category, state), delivery bucket vs average review.
4. Add slicers for month, state and category.
5. Export a PDF/screenshot and add it to the repo.
