-- ============================================================
-- QUERY 6: Rolling Revenue Metrics (30 / 60 / 90 Day Windows)
-- ============================================================
-- Business Question:
--   What is our daily revenue trend, and how do 30, 60, and
--   90-day rolling windows help us separate signal from noise?
--   Where are the anomalies worth investigating?
--
-- Why this matters:
--   Daily revenue is noisy (weekends, holidays, flash sales).
--   Rolling averages reveal the true underlying trend.
--   A spike above the 90-day average = a successful campaign.
--   A sustained drop below it = a real problem to investigate.
-- ============================================================

WITH daily_revenue AS (
    SELECT
        order_date::DATE                                   AS day,
        COUNT(DISTINCT order_id)                          AS orders,
        COUNT(DISTINCT customer_id)                       AS unique_customers,
        SUM(final_amount)                                 AS revenue,
        AVG(final_amount)                                 AS avg_order_value
    FROM orders
    WHERE status = 'delivered'
    GROUP BY order_date::DATE
),

rolling_metrics AS (
    SELECT
        day,
        orders,
        unique_customers,
        revenue,
        avg_order_value,
        -- Rolling sums
        SUM(revenue) OVER (
            ORDER BY day ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        )                                                  AS revenue_rolling_30d,
        SUM(revenue) OVER (
            ORDER BY day ROWS BETWEEN 59 PRECEDING AND CURRENT ROW
        )                                                  AS revenue_rolling_60d,
        SUM(revenue) OVER (
            ORDER BY day ROWS BETWEEN 89 PRECEDING AND CURRENT ROW
        )                                                  AS revenue_rolling_90d,
        -- Rolling averages
        AVG(revenue) OVER (
            ORDER BY day ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        )                                                  AS revenue_7d_avg,
        AVG(revenue) OVER (
            ORDER BY day ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        )                                                  AS revenue_30d_avg,
        -- Day-over-day change
        revenue - LAG(revenue) OVER (ORDER BY day)        AS dod_change,
        -- Week-over-week (same day last week)
        revenue - LAG(revenue, 7) OVER (ORDER BY day)     AS wow_change,
        -- Cumulative revenue (for YTD tracking)
        SUM(revenue) OVER (
            PARTITION BY DATE_TRUNC('year', day)
            ORDER BY day
        )                                                  AS ytd_revenue
    FROM daily_revenue
)

SELECT
    day,
    orders,
    revenue,
    ROUND(avg_order_value, 0)                             AS aov,
    ROUND(revenue_7d_avg, 0)                              AS revenue_7d_avg,
    ROUND(revenue_30d_avg, 0)                             AS revenue_30d_avg,
    ROUND(revenue_rolling_30d, 0)                         AS revenue_rolling_30d,
    ROUND(revenue_rolling_90d, 0)                         AS revenue_rolling_90d,
    ROUND(dod_change, 0)                                  AS dod_change,
    ROUND(wow_change, 0)                                  AS wow_change,
    ROUND(ytd_revenue, 0)                                 AS ytd_revenue,
    -- Anomaly flag: day revenue > 2x the 30-day average
    CASE
        WHEN revenue > 2 * revenue_30d_avg THEN 'spike'
        WHEN revenue < 0.4 * revenue_30d_avg THEN 'dip'
        ELSE 'normal'
    END                                                   AS anomaly_flag
FROM rolling_metrics
WHERE day >= '2023-02-01'   -- enough history for rolling windows
ORDER BY day;
