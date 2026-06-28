-- ============================================================
-- QUERY 2: Conversion Funnel Analysis
-- ============================================================
-- Business Question:
--   At each stage of our purchase funnel (page view → product
--   view → add to cart → checkout → purchase), how many users
--   drop off? Where is our biggest leak?
--
-- Why this matters:
--   Funnel analysis reveals exactly where marketing spend is
--   being wasted. A 70% drop at "add to cart → checkout" is a
--   UX/trust problem. A 60% drop at "checkout → purchase" is
--   a payment or pricing problem. Each has a different fix.
-- ============================================================

WITH funnel_stages AS (
    -- Count distinct users who reached each stage
    -- Using MAX to capture the furthest stage per user per day
    SELECT
        customer_id,
        event_date::DATE                               AS event_day,
        MAX(CASE WHEN event_type = 'page_view'         THEN 1 ELSE 0 END) AS reached_page_view,
        MAX(CASE WHEN event_type = 'product_view'      THEN 1 ELSE 0 END) AS reached_product_view,
        MAX(CASE WHEN event_type = 'add_to_cart'       THEN 1 ELSE 0 END) AS reached_add_to_cart,
        MAX(CASE WHEN event_type = 'checkout_started'  THEN 1 ELSE 0 END) AS reached_checkout,
        MAX(CASE WHEN event_type = 'purchase'          THEN 1 ELSE 0 END) AS reached_purchase
    FROM events
    GROUP BY customer_id, event_date::DATE
),

funnel_totals AS (
    SELECT
        SUM(reached_page_view)     AS stage_1_page_view,
        SUM(reached_product_view)  AS stage_2_product_view,
        SUM(reached_add_to_cart)   AS stage_3_add_to_cart,
        SUM(reached_checkout)      AS stage_4_checkout,
        SUM(reached_purchase)      AS stage_5_purchase
    FROM funnel_stages
),

unpivoted AS (
    SELECT 1 AS stage_order, 'Page View'        AS stage_name, stage_1_page_view    AS users FROM funnel_totals UNION ALL
    SELECT 2,                'Product View',                    stage_2_product_view          FROM funnel_totals UNION ALL
    SELECT 3,                'Add to Cart',                     stage_3_add_to_cart           FROM funnel_totals UNION ALL
    SELECT 4,                'Checkout Started',                stage_4_checkout              FROM funnel_totals UNION ALL
    SELECT 5,                'Purchase',                        stage_5_purchase              FROM funnel_totals
)

SELECT
    stage_order,
    stage_name,
    users,
    FIRST_VALUE(users) OVER (ORDER BY stage_order)         AS top_of_funnel,
    LAG(users) OVER (ORDER BY stage_order)                 AS prev_stage_users,
    -- Conversion vs. top of funnel
    ROUND(100.0 * users / FIRST_VALUE(users) OVER (ORDER BY stage_order), 1) AS pct_of_top,
    -- Step-by-step conversion (how many made it from prev stage)
    ROUND(
        100.0 * users / NULLIF(LAG(users) OVER (ORDER BY stage_order), 0),
    1)                                                     AS step_conversion_pct,
    -- Drop-off from previous stage
    LAG(users) OVER (ORDER BY stage_order) - users         AS users_dropped
FROM unpivoted
ORDER BY stage_order;
