# SQL Analytics Portfolio

**12 production-ready SQL queries solving real D2C business problems — cohort retention, funnel analysis, RFM segmentation, churn prediction, and more.**

Built and run on a realistic synthetic dataset (2,500 customers · 9,354 orders · 40,703 events) modelling a D2C wellness subscription brand, using **DuckDB** for fast, serverless SQL execution.

---

## About This Portfolio

Each query in this portfolio is structured around a real business question — the kind asked daily in product, growth, and analytics meetings. The goal is to demonstrate not just SQL syntax, but **analytical thinking**: knowing *which* question to ask, *why* it matters to the business, and *how* to translate the answer into an action.

This mirrors the work I do at Traya Health, where similar analyses drove a **14% improvement in user retention** and informed targeted intervention campaigns.

---

## Dataset

Synthetic data generated with Python (`data/generate_data.py`). Four tables:

| Table | Rows | Description |
|-------|------|-------------|
| `customers` | 2,500 | Customer demographics, acquisition channel, subscription plan |
| `orders` | 9,354 | Order-level data with product, price, discount, status |
| `products` | 8 | Product catalogue with category and list price |
| `events` | 40,703 | Funnel events: page views → purchases |

**Schema overview:**
```
customers        orders              products         events
──────────       ──────────          ──────────       ──────────
customer_id  ─── customer_id         product_id  ─── product_id
signup_date      order_id            product_name     customer_id
channel          order_date          category         event_date
city             product_id ─────────price            event_type
plan             final_amount                         session_id
age_group        discount
gender           status
```

---

## Queries

| # | Query | Business Question | Key Techniques |
|---|-------|-------------------|----------------|
| [01](queries/01_cohort_retention.sql) | **Cohort Retention** | What % of customers return in M1–M6? | CTEs, DATE_TRUNC, DATEDIFF |
| [02](queries/02_funnel_analysis.sql) | **Funnel Analysis** | Where do users drop off in the purchase funnel? | Pivot with MAX(CASE), LAG, FIRST_VALUE |
| [03](queries/03_rfm_segmentation.sql) | **RFM Segmentation** | Who are our Champions vs At-Risk customers? | NTILE, multi-condition CASE, window functions |
| [04](queries/04_customer_ltv.sql) | **Customer LTV** | What is the projected lifetime value by channel & plan? | LTV:CAC ratio, aggregations with JOIN |
| [05](queries/05_mom_growth.sql) | **MoM Growth Report** | How is revenue/new customers growing month-on-month? | LAG, rolling AVG, new vs returning split |
| [06](queries/06_rolling_metrics.sql) | **Rolling Metrics** | What is the 7/30/90-day revenue trend and where are anomalies? | Rolling SUM/AVG with ROWS BETWEEN, anomaly flag |
| [07](queries/07_product_performance.sql) | **Product Performance** | Which products drive revenue? Which are most discounted? | RANK, revenue share, discount depth % |
| [08](queries/08_churn_signals.sql) | **Churn Early Warning** | Which customers are overdue based on their purchase cadence? | Personal cadence, missed cycles, risk tiers |
| [09–12](queries/09_12_channel_plan_time_mix.sql) | **Channel Attribution** | Which channels bring the most valuable customers? | LTV by channel, repeat rate, loyalty rate |
| | **Subscription Analysis** | Which plan retains customers best? | Aggregation, retention rate by plan |
| | **Day-of-Week Pattern** | When do customers buy? When should we send campaigns? | DAYNAME, DAYOFWEEK, order index |
| | **Revenue Mix Trend** | How is revenue split across categories month by month? | PARTITION BY category, MoM growth per category |

---

## Key Findings (Sample Outputs)

### Cohort Retention — Jan 2023 cohort
| Month | Customers | Retention |
|-------|-----------|-----------|
| M0 (Jan) | 123 | 100% |
| M1 (Feb) | 67 | 54.5% |
| M2 (Mar) | 46 | 37.4% |
| M3 (Apr) | 36 | 29.3% |
| M6 (Jul) | 24 | 19.5% |

**Insight:** 19.5% retention at 6 months is a strong baseline for a subscription brand. The M0→M1 drop (100% → 54.5%) is the biggest leak — a strong week-4 re-engagement campaign here could significantly improve LTV.

---

### RFM Segmentation
| Segment | Customers | Revenue Share | Avg LTV |
|---------|-----------|---------------|---------|
| Champions | 271 | 18% | ₹5,093 |
| Loyal Customers | 590 | 27% | ₹3,462 |
| At Risk | 621 | 38% | ₹4,649 |
| Lost | ~200 | 8% | ₹1,204 |

**Insight:** The "At Risk" segment holds the most total revenue — these are high-value customers going quiet. Targeted win-back campaigns should prioritise this group before they become "Lost."

---

### Channel Attribution — LTV Quality
| Channel | Avg LTV | Repeat Rate | Orders/Customer | LTV:CAC |
|---------|---------|-------------|-----------------|---------|
| Direct | ₹3,271 | 80.9% | 3.8 | 32.7x |
| Referral | ₹3,180 | 79.1% | 3.7 | 15.9x |
| Organic Search | ₹3,052 | 76.4% | 3.6 | 20.3x |
| Paid Social | ₹3,147 | 78.6% | 3.7 | 3.9x |
| Google Ads | ₹2,961 | 75.4% | 3.5 | 3.1x |

**Insight:** Paid channels have LTV:CAC ratios of ~3–4x vs 15–32x for organic/referral. Investing in referral programs and SEO would improve blended CAC significantly.

---

## How to Run

### Requirements
```bash
pip install duckdb
```
*(No database server required — DuckDB runs entirely in-process)*

### Generate data & run all queries
```bash
# 1. Generate the synthetic dataset
python data/generate_data.py

# 2. Run all 12 queries and save outputs to /outputs
python run_all.py
```

### Run a single query
```python
import duckdb
con = duckdb.connect()
con.execute("CREATE VIEW orders AS SELECT * FROM read_csv_auto('data/orders.csv')")
con.execute("CREATE VIEW customers AS SELECT * FROM read_csv_auto('data/customers.csv')")

with open("queries/01_cohort_retention.sql") as f:
    df = con.execute(f.read()).df()

print(df)
```

---

## Techniques Demonstrated

**Window Functions**
- `LAG()` / `LEAD()` — period-over-period comparisons
- `NTILE()` — percentile scoring for RFM
- `FIRST_VALUE()` — anchoring to top-of-funnel
- `SUM() OVER (ROWS BETWEEN N PRECEDING AND CURRENT ROW)` — rolling windows
- `RANK()` / `ROW_NUMBER()` — product and customer rankings
- `PARTITION BY` — grouped window calculations

**CTEs (Common Table Expressions)**
- Multi-step analytical pipelines
- Breaking complex problems into readable, testable stages
- Recursive logic for period calculations

**Date & Time Analytics**
- Cohort month extraction with `DATE_TRUNC`
- Period arithmetic with `DATEDIFF`
- Day-of-week analysis with `DAYNAME` / `DAYOFWEEK`

**Business Analytics Patterns**
- Cohort analysis (retention curves)
- Funnel analysis (conversion tracking)
- RFM segmentation (customer scoring)
- LTV calculation (actual + projected)
- Churn prediction (cadence-based risk scoring)
- MoM/YoY growth tracking
- Anomaly detection (statistical flagging)

---

## Stack

- **SQL Engine:** [DuckDB](https://duckdb.org/) — fast, serverless, runs locally
- **Data Generation:** Python (standard library only, no external deps for data gen)
- **Execution:** Python `duckdb` client
- **Query files:** Plain `.sql` — compatible with BigQuery, PostgreSQL, Snowflake (minor syntax adjustments for `DATE_TRUNC`, `DATEDIFF`)

---

## Author

**Ankita Patil** — Senior Data Analyst | Python · SQL · GCP · Claude API

- 📧 ankiita.patiill@gmail.com
- 💼 [LinkedIn](https://linkedin.com/in/ankiita-patiill)
- 🔍 Open to Senior Data Analyst / Analytics Engineer roles in Mumbai or remote

---

*The dataset in this repository is entirely synthetic — no real customer data is used.*
