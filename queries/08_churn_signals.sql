-- ============================================================
-- QUERY 8: Churn Early Warning Signals
-- ============================================================
-- Business Question:
--   Which active customers are showing signs they're about to
--   churn? Flag customers who are overdue for their next order
--   based on their personal purchase cadence.
--
-- Why this matters:
--   Reactive churn detection (after someone stops) is too late.
--   Proactive detection uses each customer's own purchase rhythm
--   to flag those who are unusually silent. A 1-week targeted
--   intervention for "at risk" customers typically costs 5x less
--   than acquiring a replacement customer.
-- ============================================================

WITH reference_date AS (
    SELECT MAX(order_date::DATE) AS today FROM orders WHERE status = 'delivered'
),

customer_cadence AS (
    -- Build each customer's historical purchase rhythm
    SELECT
        customer_id,
        COUNT(DISTINCT order_id)                          AS total_orders,
        MIN(order_date::DATE)                             AS first_order,
        MAX(order_date::DATE)                             AS last_order,
        -- Average days between orders (personal cadence)
        CASE WHEN COUNT(DISTINCT order_id) > 1 THEN
            DATEDIFF('day', MIN(order_date::DATE), MAX(order_date::DATE))
            / (COUNT(DISTINCT order_id) - 1)
        ELSE NULL END                                     AS avg_days_between_orders,
        SUM(final_amount)                                 AS total_spend
    FROM orders
    WHERE status = 'delivered'
    GROUP BY customer_id
    HAVING COUNT(DISTINCT order_id) >= 2  -- need at least 2 orders for cadence
),

churn_signals AS (
    SELECT
        cc.customer_id,
        c.plan,
        c.channel,
        cc.total_orders,
        cc.last_order,
        cc.avg_days_between_orders,
        cc.total_spend,
        r.today,
        DATEDIFF('day', cc.last_order, r.today)           AS days_since_last_order,
        -- Expected next order date based on personal cadence
        cc.last_order + CAST(cc.avg_days_between_orders AS INTEGER) AS expected_next_order,
        -- How overdue are they?
        DATEDIFF('day',
            cc.last_order + CAST(cc.avg_days_between_orders AS INTEGER),
            r.today
        )                                                 AS days_overdue,
        -- Risk score: how many cadence cycles have they missed?
        ROUND(DATEDIFF('day', cc.last_order, r.today)
            / NULLIF(cc.avg_days_between_orders, 0), 1)  AS missed_cycles
    FROM customer_cadence    cc
    JOIN customers            c USING (customer_id)
    CROSS JOIN reference_date r
    WHERE cc.avg_days_between_orders IS NOT NULL
      AND cc.last_order < r.today - 14   -- exclude very recent purchasers
)

SELECT
    customer_id,
    plan,
    channel,
    total_orders,
    last_order,
    ROUND(avg_days_between_orders, 0)                    AS avg_purchase_cycle_days,
    days_since_last_order,
    days_overdue,
    missed_cycles,
    ROUND(total_spend, 0)                                AS total_spend,
    -- Risk tier
    CASE
        WHEN missed_cycles >= 2.5  THEN 'Critical — likely churned'
        WHEN missed_cycles >= 1.5  THEN 'High risk — overdue >1.5x'
        WHEN missed_cycles >= 1.0  THEN 'Medium risk — missed one cycle'
        ELSE 'Monitor'
    END                                                  AS churn_risk_tier,
    -- Suggested action
    CASE
        WHEN missed_cycles >= 2.5  THEN 'Win-back campaign with 20% discount'
        WHEN missed_cycles >= 1.5  THEN 'Personalised re-engagement email'
        WHEN missed_cycles >= 1.0  THEN 'Gentle reminder + free shipping offer'
        ELSE 'No action needed'
    END                                                  AS recommended_action
FROM churn_signals
WHERE missed_cycles >= 1.0    -- only surface at-risk customers
ORDER BY missed_cycles DESC, total_spend DESC;
