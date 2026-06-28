-- ============================================================
-- QUERY 7: Product Performance & Category Analysis
-- ============================================================
-- Business Question:
--   Which products drive the most revenue? Which have the
--   best margins (low discount usage)? Which are frequently
--   bought together (cross-sell opportunities)?
--
-- Why this matters:
--   Product mix decisions affect margins directly. If your
--   top-selling product is also your most discounted one,
--   you may be subsidising revenue. Basket analysis reveals
--   cross-sell opportunities that marketing can activate.
-- ============================================================

-- PART A: Individual product performance
WITH product_metrics AS (
    SELECT
        o.product_id,
        o.product_name,
        o.category,
        p.price                                            AS list_price,
        COUNT(DISTINCT o.order_id)                        AS total_orders,
        COUNT(DISTINCT o.customer_id)                     AS unique_customers,
        SUM(o.quantity)                                   AS total_units_sold,
        SUM(o.final_amount)                               AS total_revenue,
        AVG(o.final_amount)                               AS avg_selling_price,
        AVG(o.discount)                                   AS avg_discount,
        SUM(o.discount)                                   AS total_discount_given,
        -- Return / cancellation rate
        COUNT(DISTINCT CASE WHEN o.status IN ('returned','cancelled')
            THEN o.order_id END)                          AS returns_cancels,
        COUNT(DISTINCT CASE WHEN o.status IN ('returned','cancelled')
            THEN o.order_id END) * 1.0
            / NULLIF(COUNT(DISTINCT o.order_id), 0)      AS return_rate
    FROM orders        o
    JOIN products      p USING (product_id)
    GROUP BY o.product_id, o.product_name, o.category, p.price
),

ranked AS (
    SELECT
        *,
        ROUND(100.0 * total_revenue / SUM(total_revenue) OVER(), 1) AS revenue_share_pct,
        ROUND(100.0 * avg_discount / NULLIF(list_price, 0), 1)       AS discount_depth_pct,
        RANK() OVER (ORDER BY total_revenue DESC)                    AS revenue_rank
    FROM product_metrics
)

SELECT
    revenue_rank,
    product_name,
    category,
    list_price,
    total_orders,
    unique_customers,
    total_units_sold,
    ROUND(total_revenue, 0)                               AS total_revenue,
    revenue_share_pct,
    ROUND(avg_selling_price, 0)                          AS avg_selling_price,
    ROUND(avg_discount, 0)                               AS avg_discount_given,
    discount_depth_pct,
    ROUND(return_rate * 100, 1)                          AS return_rate_pct
FROM ranked
ORDER BY revenue_rank;
