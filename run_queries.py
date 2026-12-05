"""Loads the CSVs in ./data into SQLite, runs every query in queries.sql, saves results.json.
Works with synthetic data or the real Olist CSVs (same file names/columns).

Real Olist file names -> expected names here:
  olist_orders_dataset.csv -> orders.csv, olist_order_items_dataset.csv -> order_items.csv,
  olist_order_reviews_dataset.csv -> order_reviews.csv, olist_order_payments_dataset.csv -> order_payments.csv,
  olist_customers_dataset.csv -> customers.csv, olist_products_dataset.csv -> products.csv,
  olist_sellers_dataset.csv -> sellers.csv
(Real products table also needs the category translation if you want English names.)
"""
import json
import re
import sqlite3
from pathlib import Path

import pandas as pd

HERE = Path(__file__).parent
DATA = HERE / "data"

con = sqlite3.connect(HERE / "ecommerce.db")
for csv in DATA.glob("*.csv"):
    pd.read_csv(csv).to_sql(csv.stem, con, if_exists="replace", index=False)

sql = (HERE / "queries.sql").read_text()
blocks = re.split(r"^-- name: (\w+)\s*$", sql, flags=re.M)
results = {}
for name, body in zip(blocks[1::2], blocks[2::2]):
    df = pd.read_sql_query(body.strip(), con)
    results[name] = df.to_dict(orient="records")
    print(f"\n== {name} ({len(df)} rows)")
    print(df.head(12).to_string(index=False))

(HERE / "results.json").write_text(json.dumps(results, indent=1, default=str))
print("\nsaved results.json")
