-- ============================================================
-- QUERY 4: Customer Lifetime Value (LTV) Analysis
-- ============================================================
-- Business Question:
--   What is the expected total revenue from a customer over
--   their lifetime with us? How does LTV differ by acquisition
--   channel and subscription plan? What is our payback period?
--
-- Why this matters:
--   LTV vs CAC (Customer Acquisition Cost) is the most
--   important ratio in D2C. If LTV < CAC, you're losing money
--   on every customer. Knowing LTV by channel tells you where
--   to increase ad spend and where to cut it.
-- ============================================================

WITH customer_revenue AS (
    SELECT
        o.customer_id,
        MIN(o.order_date::DATE)                             AS first_order_date,
        MAX(o.order_date::DATE)                             AS last_order_date,
        COUNT(DISTINCT DATE_TRUNC('month', o.order_date::DATE)) AS active_months,
        COUNT(DISTINCT o.order_id)                          AS total_orders,
        SUM(o.final_amount)                                 AS total_revenue,
        AVG(o.final_amount)                                 AS avg_order_value
    FROM orders o
    WHERE o.status = 'delivered'
    GROUP BY o.customer_id
),

customer_ltv AS (
    SELECT
        cr.customer_id,
        c.channel,
        c.plan,
        c.city,
        cr.first_order_date,
        cr.last_order_date,
        cr.total_orders,
        cr.active_months,
        cr.total_revenue,
        cr.avg_order_value,
        DATEDIFF('month', cr.first_order_date, cr.last_order_date) + 1 AS lifespan_months,
        -- Monthly revenue rate for this customer
        ROUND(cr.total_revenue / NULLIF(
            DATEDIFF('month', cr.first_order_date, cr.last_order_date) + 1, 0
        ), 2)                                               AS monthly_revenue_rate,
        -- Projected 12-month LTV = monthly rate × 12
        ROUND(cr.total_revenue / NULLIF(
            DATEDIFF('month', cr.first_order_date, cr.last_order_date) + 1, 0
        ) * 12, 0)                                          AS projected_ltv_12m
    FROM customer_revenue    cr
    JOIN customers            c USING (customer_id)
)

-- Aggregate by channel and plan
SELECT
    channel,
    plan,
    COUNT(customer_id)                                     AS customers,
    ROUND(AVG(total_orders), 1)                           AS avg_orders_per_customer,
    ROUND(AVG(avg_order_value), 0)                        AS avg_order_value,
    ROUND(AVG(total_revenue), 0)                          AS avg_actual_ltv,
    ROUND(AVG(projected_ltv_12m), 0)                      AS avg_projected_ltv_12m,
    ROUND(AVG(lifespan_months), 1)                        AS avg_lifespan_months,
    -- LTV:CAC proxy — estimated CAC by channel
    ROUND(AVG(projected_ltv_12m) / CASE channel
        WHEN 'paid_social'     THEN 800
        WHEN 'google_ads'      THEN 950
        WHEN 'influencer'      THEN 600
        WHEN 'referral'        THEN 200
        WHEN 'organic_search'  THEN 150
        WHEN 'direct'          THEN 100
        ELSE 500
    END, 2)                                               AS ltv_cac_ratio
FROM customer_ltv
GROUP BY channel, plan
ORDER BY avg_projected_ltv_12m DESC;
