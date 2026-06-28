-- ============================================================
-- QUERY 3: RFM Customer Segmentation
-- ============================================================
-- Business Question:
--   Segment customers by their purchase behaviour:
--   Recency (how recently?), Frequency (how often?),
--   Monetary (how much?). Identify Champions, At-Risk
--   customers, and Lost customers.
--
-- Why this matters:
--   RFM lets you tailor campaigns precisely. "Champions" get
--   loyalty rewards. "At Risk" customers get win-back emails.
--   "Lost" customers get heavy discounts. Generic mass emails
--   convert at 1-2%; RFM-targeted emails convert at 8-12%.
-- ============================================================

WITH reference_date AS (
    SELECT MAX(order_date::DATE) AS max_date
    FROM orders
    WHERE status = 'delivered'
),

customer_rfm_raw AS (
    SELECT
        o.customer_id,
        DATEDIFF('day', MAX(o.order_date::DATE), r.max_date)  AS recency_days,
        COUNT(DISTINCT o.order_id)                            AS frequency,
        SUM(o.final_amount)                                   AS monetary
    FROM orders       o
    CROSS JOIN reference_date r
    WHERE o.status = 'delivered'
    GROUP BY o.customer_id, r.max_date
),

rfm_scores AS (
    SELECT
        customer_id,
        recency_days,
        frequency,
        monetary,
        -- Score 5 (best) to 1 (worst) using NTILE
        -- Recency: lower days = better, so reverse the order
        6 - NTILE(5) OVER (ORDER BY recency_days DESC)   AS r_score,
        NTILE(5) OVER (ORDER BY frequency ASC)           AS f_score,
        NTILE(5) OVER (ORDER BY monetary ASC)            AS m_score
    FROM customer_rfm_raw
),

rfm_labeled AS (
    SELECT
        customer_id,
        recency_days,
        frequency,
        monetary,
        r_score,
        f_score,
        m_score,
        ROUND((r_score + f_score + m_score) / 3.0, 2)   AS rfm_avg,
        CONCAT(r_score, f_score, m_score)                AS rfm_cell,
        CASE
            WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4
                THEN 'Champions'
            WHEN r_score >= 3 AND f_score >= 3
                THEN 'Loyal Customers'
            WHEN r_score >= 4 AND f_score <= 2
                THEN 'New Customers'
            WHEN r_score >= 3 AND f_score >= 1 AND m_score >= 3
                THEN 'Potential Loyalists'
            WHEN r_score <= 2 AND f_score >= 3
                THEN 'At Risk'
            WHEN r_score <= 2 AND f_score >= 4
                THEN 'Cant Lose Them'
            WHEN r_score <= 2 AND f_score <= 2
                THEN 'Lost'
            ELSE 'Needs Attention'
        END                                              AS segment
    FROM rfm_scores
)

-- Summary by segment (for dashboards)
SELECT
    segment,
    COUNT(customer_id)                                   AS customer_count,
    ROUND(100.0 * COUNT(customer_id) / SUM(COUNT(customer_id)) OVER(), 1) AS pct_of_total,
    ROUND(AVG(recency_days), 0)                         AS avg_recency_days,
    ROUND(AVG(frequency), 1)                            AS avg_orders,
    ROUND(AVG(monetary), 0)                             AS avg_revenue,
    ROUND(SUM(monetary), 0)                             AS total_revenue,
    ROUND(AVG(rfm_avg), 2)                              AS avg_rfm_score
FROM rfm_labeled
GROUP BY segment
ORDER BY total_revenue DESC;
