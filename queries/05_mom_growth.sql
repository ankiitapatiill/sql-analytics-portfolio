-- ============================================================
-- QUERY 5: Month-over-Month (MoM) Business Growth Report
-- ============================================================
-- Business Question:
--   How is the business growing month by month? Track revenue,
--   orders, new customers, and repeat customer rate. Flag months
--   where growth decelerated or reversed.
--
-- Why this matters:
--   MoM growth is the primary health metric for D2C brands.
--   Tracking new vs returning revenue separately tells you
--   whether growth is driven by acquisition or retention —
--   two very different problems requiring different solutions.
-- ============================================================

WITH monthly_orders AS (
    SELECT
        DATE_TRUNC('month', order_date::DATE)              AS month,
        customer_id,
        order_id,
        final_amount,
        status
    FROM orders
    WHERE status = 'delivered'
),

first_orders AS (
    SELECT customer_id, MIN(DATE_TRUNC('month', order_date::DATE)) AS first_month
    FROM orders
    WHERE status = 'delivered'
    GROUP BY customer_id
),

monthly_metrics AS (
    SELECT
        mo.month,
        COUNT(DISTINCT mo.order_id)                        AS total_orders,
        SUM(mo.final_amount)                               AS total_revenue,
        COUNT(DISTINCT mo.customer_id)                     AS active_customers,
        -- New customers = those whose first order was this month
        COUNT(DISTINCT CASE
            WHEN fo.first_month = mo.month THEN mo.customer_id
        END)                                               AS new_customers,
        -- Returning customers
        COUNT(DISTINCT CASE
            WHEN fo.first_month < mo.month THEN mo.customer_id
        END)                                               AS returning_customers,
        -- Revenue from new vs returning
        SUM(CASE WHEN fo.first_month = mo.month  THEN mo.final_amount END)  AS new_revenue,
        SUM(CASE WHEN fo.first_month < mo.month  THEN mo.final_amount END)  AS returning_revenue,
        ROUND(AVG(mo.final_amount), 0)                    AS avg_order_value
    FROM monthly_orders     mo
    LEFT JOIN first_orders  fo USING (customer_id)
    GROUP BY mo.month
)

SELECT
    month,
    total_orders,
    total_revenue,
    active_customers,
    new_customers,
    returning_customers,
    ROUND(100.0 * returning_customers / NULLIF(active_customers, 0), 1) AS repeat_customer_pct,
    new_revenue,
    returning_revenue,
    avg_order_value,
    -- Month-over-Month changes using LAG
    LAG(total_revenue)    OVER (ORDER BY month)            AS prev_month_revenue,
    LAG(total_orders)     OVER (ORDER BY month)            AS prev_month_orders,
    LAG(new_customers)    OVER (ORDER BY month)            AS prev_month_new_customers,
    ROUND(100.0 * (total_revenue - LAG(total_revenue) OVER (ORDER BY month))
        / NULLIF(LAG(total_revenue) OVER (ORDER BY month), 0), 1) AS revenue_mom_pct,
    ROUND(100.0 * (total_orders - LAG(total_orders) OVER (ORDER BY month))
        / NULLIF(LAG(total_orders) OVER (ORDER BY month), 0), 1)  AS orders_mom_pct,
    ROUND(100.0 * (new_customers - LAG(new_customers) OVER (ORDER BY month))
        / NULLIF(LAG(new_customers) OVER (ORDER BY month), 0), 1) AS new_customers_mom_pct,
    -- 3-month rolling average revenue (smooths out seasonal noise)
    ROUND(AVG(total_revenue) OVER (
        ORDER BY month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ), 0)                                                  AS revenue_3m_rolling_avg
FROM monthly_metrics
ORDER BY month;
