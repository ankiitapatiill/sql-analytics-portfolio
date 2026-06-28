-- ============================================================
-- QUERY 1: Monthly Cohort Retention Analysis
-- ============================================================
-- Business Question:
--   Of customers who first purchased in month X, what % came
--   back to purchase again in subsequent months (M1, M2, ... M6)?
--
-- Why this matters:
--   Cohort retention is the single best indicator of product-market
--   fit. A flat retention curve (e.g. 40% at M6) means you have a
--   loyal base. A curve that drops to near zero means churn is a
--   critical problem. At Traya Health, cohort analysis like this
--   directly informed our 14% retention improvement.
-- ============================================================

WITH first_orders AS (
    -- Find each customer's very first purchase month (their cohort)
    SELECT
        customer_id,
        DATE_TRUNC('month', MIN(order_date::DATE))     AS cohort_month
    FROM orders
    WHERE status = 'delivered'
    GROUP BY customer_id
),

monthly_orders AS (
    -- All months in which each customer made a purchase
    SELECT DISTINCT
        customer_id,
        DATE_TRUNC('month', order_date::DATE)          AS order_month
    FROM orders
    WHERE status = 'delivered'
),

cohort_data AS (
    -- Join to compute how many months after cohort each purchase happened
    SELECT
        f.customer_id,
        f.cohort_month,
        DATEDIFF('month', f.cohort_month, m.order_month) AS month_number
    FROM first_orders      f
    JOIN monthly_orders    m USING (customer_id)
),

cohort_sizes AS (
    -- How many customers are in each cohort?
    SELECT
        cohort_month,
        COUNT(DISTINCT customer_id)                    AS cohort_size
    FROM cohort_data
    WHERE month_number = 0
    GROUP BY cohort_month
),

retention_counts AS (
    -- How many returned at each month offset?
    SELECT
        cohort_month,
        month_number,
        COUNT(DISTINCT customer_id)                    AS retained_customers
    FROM cohort_data
    GROUP BY cohort_month, month_number
)

SELECT
    r.cohort_month,
    s.cohort_size,
    r.month_number,
    r.retained_customers,
    ROUND(100.0 * r.retained_customers / s.cohort_size, 1) AS retention_pct
FROM retention_counts    r
JOIN cohort_sizes        s USING (cohort_month)
WHERE r.month_number BETWEEN 0 AND 6          -- Show M0 through M6
  AND r.cohort_month >= '2023-01-01'
  AND r.cohort_month <  '2024-01-01'          -- Full-year cohorts only
ORDER BY r.cohort_month, r.month_number;
