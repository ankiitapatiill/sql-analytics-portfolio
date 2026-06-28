-- ============================================================
-- QUERY 9: Channel Attribution & Acquisition Quality
-- ============================================================
-- Business Question:
--   Which acquisition channels bring not just the most customers
--   but the BEST customers? Compare channels by LTV, repeat
--   purchase rate, and average order value.
--
-- Why this matters:
--   Volume metrics (clicks, signups) are vanity. What matters
--   is post-acquisition behaviour. A referral customer who buys
--   4x/year is worth more than a paid-social customer who buys
--   once and churns — even if the referral channel is smaller.
-- ============================================================

WITH channel_performance AS (
    SELECT
        c.channel,
        COUNT(DISTINCT c.customer_id)                     AS total_customers,
        COUNT(DISTINCT o.order_id)                        AS total_orders,
        SUM(o.final_amount)                               AS total_revenue,
        COUNT(DISTINCT o.customer_id)                     AS purchasing_customers,
        -- Customers with 2+ orders (defined as "retained")
        COUNT(DISTINCT CASE
            WHEN ord_count.n_orders >= 2 THEN c.customer_id
        END)                                              AS repeat_customers,
        -- Customers with 4+ orders (loyal)
        COUNT(DISTINCT CASE
            WHEN ord_count.n_orders >= 4 THEN c.customer_id
        END)                                              AS loyal_customers
    FROM customers          c
    LEFT JOIN orders        o  ON o.customer_id = c.customer_id AND o.status = 'delivered'
    LEFT JOIN (
        SELECT customer_id, COUNT(DISTINCT order_id) AS n_orders
        FROM orders WHERE status = 'delivered' GROUP BY customer_id
    )                       ord_count ON ord_count.customer_id = c.customer_id
    GROUP BY c.channel
)

SELECT
    channel,
    total_customers,
    purchasing_customers,
    ROUND(100.0 * purchasing_customers / NULLIF(total_customers, 0), 1) AS conversion_pct,
    total_orders,
    ROUND(total_orders * 1.0 / NULLIF(purchasing_customers, 0), 2)    AS orders_per_customer,
    ROUND(total_revenue / NULLIF(purchasing_customers, 0), 0)          AS avg_ltv,
    ROUND(total_revenue / NULLIF(total_orders, 0), 0)                  AS avg_order_value,
    repeat_customers,
    ROUND(100.0 * repeat_customers / NULLIF(purchasing_customers, 0), 1) AS repeat_rate_pct,
    loyal_customers,
    ROUND(100.0 * loyal_customers  / NULLIF(purchasing_customers, 0), 1) AS loyalty_rate_pct,
    ROUND(100.0 * total_revenue / SUM(total_revenue) OVER(), 1)         AS revenue_share_pct
FROM channel_performance
ORDER BY avg_ltv DESC;


-- ============================================================
-- QUERY 10: Subscription Plan Upgrade / Downgrade Analysis
-- ============================================================
-- Business Question:
--   How does spending behaviour differ by subscription plan?
--   Which plan retains customers best? Which plan should we
--   prioritise for upsell campaigns?
-- ============================================================

WITH plan_metrics AS (
    SELECT
        c.plan,
        COUNT(DISTINCT c.customer_id)                     AS customers,
        COUNT(DISTINCT o.order_id)                        AS orders,
        SUM(o.final_amount)                               AS revenue,
        AVG(o.final_amount)                               AS avg_order_value,
        -- Purchase frequency
        COUNT(DISTINCT o.order_id) * 1.0
            / NULLIF(COUNT(DISTINCT c.customer_id), 0)   AS orders_per_customer,
        -- Customers who placed 3+ orders = likely retained
        COUNT(DISTINCT CASE
            WHEN sub.n >= 3 THEN c.customer_id END)       AS retained_3plus,
        AVG(sub.n)                                        AS avg_orders
    FROM customers          c
    LEFT JOIN orders        o   ON o.customer_id = c.customer_id AND o.status = 'delivered'
    LEFT JOIN (
        SELECT customer_id, COUNT(DISTINCT order_id) AS n
        FROM orders WHERE status = 'delivered' GROUP BY customer_id
    )                       sub ON sub.customer_id = c.customer_id
    GROUP BY c.plan
)

SELECT
    plan,
    customers,
    orders,
    ROUND(revenue, 0)                                    AS total_revenue,
    ROUND(avg_order_value, 0)                            AS avg_order_value,
    ROUND(orders_per_customer, 2)                        AS orders_per_customer,
    ROUND(avg_orders, 1)                                 AS avg_lifetime_orders,
    retained_3plus,
    ROUND(100.0 * retained_3plus / NULLIF(customers, 0), 1) AS retention_rate_pct,
    ROUND(revenue / NULLIF(customers, 0), 0)             AS avg_ltv
FROM plan_metrics
ORDER BY avg_ltv DESC;


-- ============================================================
-- QUERY 11: Day-of-Week & Hour Purchasing Behaviour
-- ============================================================
-- Business Question:
--   On which days of the week do customers purchase most?
--   How should this inform when we send campaigns and push
--   notifications?
--
-- Why this matters:
--   Sending a campaign at 2 PM Tuesday vs 10 AM Saturday can
--   double conversion rates. This query surfaces the natural
--   purchase rhythm of our customer base.
-- ============================================================

WITH day_analysis AS (
    SELECT
        DAYNAME(order_date::DATE)                         AS day_of_week,
        DAYOFWEEK(order_date::DATE)                       AS day_num,
        COUNT(DISTINCT order_id)                          AS orders,
        COUNT(DISTINCT customer_id)                       AS unique_customers,
        SUM(final_amount)                                 AS revenue,
        AVG(final_amount)                                 AS avg_order_value
    FROM orders
    WHERE status = 'delivered'
    GROUP BY day_of_week, day_num
)

SELECT
    day_of_week,
    orders,
    unique_customers,
    ROUND(revenue, 0)                                    AS revenue,
    ROUND(avg_order_value, 0)                            AS avg_order_value,
    ROUND(100.0 * orders / SUM(orders) OVER(), 1)        AS pct_of_orders,
    -- Relative index: 100 = average, >100 = above average
    ROUND(100.0 * orders / (SUM(orders) OVER() / 7.0), 0) AS order_index
FROM day_analysis
ORDER BY day_num;


-- ============================================================
-- QUERY 12: Revenue Mix & Category Trend (Pivot-style)
-- ============================================================
-- Business Question:
--   How is revenue split across product categories each month?
--   Is any category growing faster or declining?
--
-- Why this matters:
--   If "Supplements" revenue is growing while "Hair Care" is
--   flat, the product team should investigate. Are we cross-
--   selling successfully? Is the core product losing relevance?
-- ============================================================

WITH monthly_category AS (
    SELECT
        DATE_TRUNC('month', order_date::DATE)             AS month,
        category,
        SUM(final_amount)                                 AS revenue,
        COUNT(DISTINCT order_id)                          AS orders,
        COUNT(DISTINCT customer_id)                       AS customers
    FROM orders
    WHERE status = 'delivered'
    GROUP BY month, category
),

with_prev AS (
    SELECT
        month,
        category,
        revenue,
        orders,
        customers,
        LAG(revenue) OVER (PARTITION BY category ORDER BY month) AS prev_month_rev,
        SUM(revenue) OVER (PARTITION BY month)            AS month_total_revenue
    FROM monthly_category
)

SELECT
    month,
    category,
    ROUND(revenue, 0)                                    AS revenue,
    orders,
    customers,
    ROUND(100.0 * revenue / NULLIF(month_total_revenue, 0), 1) AS category_revenue_share_pct,
    ROUND(100.0 * (revenue - prev_month_rev) / NULLIF(prev_month_rev, 0), 1) AS mom_growth_pct
FROM with_prev
ORDER BY month, revenue DESC;
