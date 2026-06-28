"""
run_all.py — Execute all SQL queries against DuckDB and save CSV outputs.
Usage:  python run_all.py
"""
import duckdb
import os, sys

BASE  = os.path.dirname(__file__)
DATA  = os.path.join(BASE, "data")
QRY   = os.path.join(BASE, "queries")
OUT   = os.path.join(BASE, "outputs")
os.makedirs(OUT, exist_ok=True)

con = duckdb.connect()

# Load all CSVs as views
for csv_name in ["customers", "orders", "products", "events"]:
    path = os.path.join(DATA, f"{csv_name}.csv")
    con.execute(f"CREATE VIEW {csv_name} AS SELECT * FROM read_csv_auto('{path}')")

print("✅ Tables loaded\n")

QUERIES = [
    ("01_cohort_retention",          "queries/01_cohort_retention.sql"),
    ("02_funnel_analysis",           "queries/02_funnel_analysis.sql"),
    ("03_rfm_segmentation",          "queries/03_rfm_segmentation.sql"),
    ("04_customer_ltv",              "queries/04_customer_ltv.sql"),
    ("05_mom_growth",                "queries/05_mom_growth.sql"),
    ("06_rolling_metrics",           "queries/06_rolling_metrics.sql"),
    ("07_product_performance",       "queries/07_product_performance.sql"),
    ("08_churn_signals",             "queries/08_churn_signals.sql"),
    ("09_channel_attribution",       None),
    ("10_subscription_analysis",     None),
    ("11_day_of_week",               None),
    ("12_revenue_mix",               None),
]

# Queries 9-12 are in one file; split by the separator
multi_file = os.path.join(BASE, "queries/09_12_channel_plan_time_mix.sql")
with open(multi_file) as f:
    raw = f.read()

# Split on the pattern that starts each numbered query
import re
parts = re.split(r'(?=-- ={10,}[\s\S]{1,5}QUERY (?:9|10|11|12))', raw)
multi_queries = {}
labels = ["09_channel_attribution", "10_subscription_analysis",
          "11_day_of_week", "12_revenue_mix"]
for i, part in enumerate([p for p in parts if p.strip()]):
    if i < len(labels):
        # Extract the last SELECT statement (the actual query)
        # Each part may have multiple SELECT blocks; take all of them
        multi_queries[labels[i]] = part.strip()

errors = []
for name, sql_file in QUERIES:
    try:
        if sql_file:
            with open(os.path.join(BASE, sql_file)) as f:
                sql = f.read()
        else:
            sql = multi_queries.get(name, "")
            if not sql:
                print(f"  ⚠  {name}: query not found, skipping")
                continue

        df = con.execute(sql).df()
        out_path = os.path.join(OUT, f"{name}.csv")
        df.to_csv(out_path, index=False)
        print(f"  ✓  {name}: {len(df)} rows → {name}.csv")

    except Exception as e:
        print(f"  ✗  {name}: ERROR — {e}")
        errors.append((name, str(e)))

print(f"\nDone. {len(QUERIES) - len(errors)} queries succeeded, {len(errors)} failed.")
if errors:
    for n, e in errors:
        print(f"  ✗ {n}: {e}")
    sys.exit(1)
