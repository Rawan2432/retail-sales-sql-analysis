-- ============================================================
-- Retail Sales Analysis — 18 business questions answered in SQL
-- Author: Rawan Alaa
--
-- Conventions used in every query:
--   * Revenue counts COMPLETED orders only, unless the question
--     is explicitly about cancellations/returns.
--   * Line revenue = quantity * unit_price * (1 - discount).
--   * Money is in Egyptian pounds (EGP), rounded to whole pounds.
-- ============================================================


-- Q1. Headline KPIs: how much revenue, how many orders, what is
--     the average order value (AOV)?
SELECT
    COUNT(DISTINCT o.order_id)                              AS completed_orders,
    ROUND(SUM(oi.quantity * oi.unit_price * (1 - oi.discount))) AS total_revenue_egp,
    ROUND(SUM(oi.quantity * oi.unit_price * (1 - oi.discount))
          / COUNT(DISTINCT o.order_id))                     AS avg_order_value_egp,
    COUNT(DISTINCT o.customer_id)                           AS buying_customers
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.status = 'completed';


-- Q2. Monthly revenue trend: which months make the money?
SELECT
    strftime('%Y-%m', o.order_date)                         AS month,
    COUNT(DISTINCT o.order_id)                              AS orders,
    ROUND(SUM(oi.quantity * oi.unit_price * (1 - oi.discount))) AS revenue_egp
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.status = 'completed'
GROUP BY month
ORDER BY month;


-- Q3. Revenue by category, with each category's share of total.
WITH category_revenue AS (
    SELECT
        p.category,
        SUM(oi.quantity * oi.unit_price * (1 - oi.discount)) AS revenue
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    JOIN products p     ON p.product_id = oi.product_id
    WHERE o.status = 'completed'
    GROUP BY p.category
)
SELECT
    category,
    ROUND(revenue)                                          AS revenue_egp,
    ROUND(100.0 * revenue / SUM(revenue) OVER (), 1)        AS share_pct
FROM category_revenue
ORDER BY revenue DESC;


-- Q4. Top 10 products by revenue (and units sold).
SELECT
    p.product_name,
    p.category,
    SUM(oi.quantity)                                        AS units_sold,
    ROUND(SUM(oi.quantity * oi.unit_price * (1 - oi.discount))) AS revenue_egp
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
JOIN products p     ON p.product_id = oi.product_id
WHERE o.status = 'completed'
GROUP BY p.product_id, p.product_name, p.category
ORDER BY revenue_egp DESC
LIMIT 10;


-- Q5. Top 10 customers by total spend.
SELECT
    c.first_name || ' ' || c.last_name                      AS customer,
    c.city,
    COUNT(DISTINCT o.order_id)                              AS orders,
    ROUND(SUM(oi.quantity * oi.unit_price * (1 - oi.discount))) AS total_spend_egp
FROM customers c
JOIN orders o       ON o.customer_id = c.customer_id
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.status = 'completed'
GROUP BY c.customer_id, customer, c.city
ORDER BY total_spend_egp DESC
LIMIT 10;


-- Q6. Where are the customers, and where does revenue come from?
SELECT
    c.city,
    COUNT(DISTINCT c.customer_id)                           AS customers,
    COUNT(DISTINCT o.order_id)                              AS completed_orders,
    ROUND(COALESCE(SUM(oi.quantity * oi.unit_price * (1 - oi.discount)), 0)) AS revenue_egp
FROM customers c
LEFT JOIN orders o
       ON o.customer_id = c.customer_id AND o.status = 'completed'
LEFT JOIN order_items oi ON oi.order_id = o.order_id
GROUP BY c.city
ORDER BY revenue_egp DESC;


-- Q7. Repeat vs one-time buyers: how loyal is the customer base?
SELECT
    CASE WHEN order_count = 1 THEN 'One-time' ELSE 'Repeat (2+)' END AS segment,
    COUNT(*)                                                AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)      AS share_pct
FROM (
    SELECT customer_id, COUNT(*) AS order_count
    FROM orders
    WHERE status = 'completed'
    GROUP BY customer_id
) per_customer
GROUP BY segment
ORDER BY customers DESC;


-- Q8. Online vs store: which channel has the bigger basket?
SELECT
    o.channel,
    COUNT(DISTINCT o.order_id)                              AS orders,
    ROUND(SUM(oi.quantity * oi.unit_price * (1 - oi.discount))) AS revenue_egp,
    ROUND(SUM(oi.quantity * oi.unit_price * (1 - oi.discount))
          / COUNT(DISTINCT o.order_id))                     AS avg_order_value_egp
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.status = 'completed'
GROUP BY o.channel
ORDER BY revenue_egp DESC;


-- Q9. Order health: what share of orders is cancelled or returned?
SELECT
    status,
    COUNT(*)                                                AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)      AS share_pct
FROM orders
GROUP BY status
ORDER BY orders DESC;


-- Q10. Discount bands: how much revenue is given away in discounts?
SELECT
    CASE
        WHEN oi.discount = 0    THEN 'No discount'
        WHEN oi.discount <= 0.10 THEN '1-10%'
        WHEN oi.discount <= 0.20 THEN '11-20%'
        ELSE 'Over 20%'
    END                                                     AS discount_band,
    COUNT(*)                                                AS order_lines,
    ROUND(SUM(oi.quantity * oi.unit_price * (1 - oi.discount))) AS revenue_egp,
    ROUND(SUM(oi.quantity * oi.unit_price * oi.discount))   AS discount_given_egp
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.status = 'completed'
GROUP BY discount_band
ORDER BY MIN(oi.discount);


-- Q11. Customer growth: signups per month with a running total.
SELECT
    month,
    new_customers,
    SUM(new_customers) OVER (ORDER BY month)                AS cumulative_customers
FROM (
    SELECT strftime('%Y-%m', signup_date) AS month, COUNT(*) AS new_customers
    FROM customers
    GROUP BY month
) monthly
ORDER BY month;


-- Q12. Month-over-month revenue growth (LAG window function).
WITH monthly AS (
    SELECT
        strftime('%Y-%m', o.order_date) AS month,
        SUM(oi.quantity * oi.unit_price * (1 - oi.discount)) AS revenue
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.status = 'completed'
    GROUP BY month
)
SELECT
    month,
    ROUND(revenue)                                          AS revenue_egp,
    ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY month))
          / LAG(revenue) OVER (ORDER BY month), 1)          AS growth_pct
FROM monthly
ORDER BY month;


-- Q13. Best-selling product inside each category (ROW_NUMBER).
WITH product_revenue AS (
    SELECT
        p.category,
        p.product_name,
        SUM(oi.quantity * oi.unit_price * (1 - oi.discount)) AS revenue,
        ROW_NUMBER() OVER (
            PARTITION BY p.category
            ORDER BY SUM(oi.quantity * oi.unit_price * (1 - oi.discount)) DESC
        ) AS rn
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    JOIN products p     ON p.product_id = oi.product_id
    WHERE o.status = 'completed'
    GROUP BY p.category, p.product_name
)
SELECT category, product_name, ROUND(revenue) AS revenue_egp
FROM product_revenue
WHERE rn = 1
ORDER BY revenue DESC;


-- Q14. Customers who spent more than the average customer (subquery).
SELECT
    c.first_name || ' ' || c.last_name                      AS customer,
    c.city,
    ROUND(SUM(oi.quantity * oi.unit_price * (1 - oi.discount))) AS total_spend_egp
FROM customers c
JOIN orders o       ON o.customer_id = c.customer_id
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.status = 'completed'
GROUP BY c.customer_id, customer, c.city
HAVING total_spend_egp > (
    SELECT AVG(customer_total)
    FROM (
        SELECT SUM(oi2.quantity * oi2.unit_price * (1 - oi2.discount)) AS customer_total
        FROM orders o2
        JOIN order_items oi2 ON oi2.order_id = o2.order_id
        WHERE o2.status = 'completed'
        GROUP BY o2.customer_id
    )
)
ORDER BY total_spend_egp DESC;


-- Q15. Inactive customers: signed up but never bought, or last
--      completed order more than 90 days before the latest order.
SELECT
    c.first_name || ' ' || c.last_name                      AS customer,
    c.city,
    c.signup_date,
    MAX(o.order_date)                                       AS last_completed_order
FROM customers c
LEFT JOIN orders o
       ON o.customer_id = c.customer_id AND o.status = 'completed'
GROUP BY c.customer_id, customer, c.city, c.signup_date
HAVING last_completed_order IS NULL
    OR last_completed_order < date((SELECT MAX(order_date) FROM orders), '-90 days')
ORDER BY last_completed_order;


-- Q16. RFM-style segmentation: Champions, Loyal, Promising, At Risk.
WITH rfm AS (
    SELECT
        c.customer_id,
        CAST(julianday((SELECT MAX(order_date) FROM orders))
             - julianday(MAX(o.order_date)) AS INTEGER)     AS recency_days,
        COUNT(DISTINCT o.order_id)                          AS frequency,
        SUM(oi.quantity * oi.unit_price * (1 - oi.discount)) AS monetary
    FROM customers c
    JOIN orders o       ON o.customer_id = c.customer_id
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.status = 'completed'
    GROUP BY c.customer_id
),
segmented AS (
    SELECT
        CASE
            WHEN recency_days <= 90 AND frequency >= 4 THEN 'Champions'
            WHEN frequency >= 3                       THEN 'Loyal'
            WHEN recency_days <= 90                   THEN 'Promising'
            ELSE 'At Risk'
        END AS segment,
        monetary
    FROM rfm
)
SELECT
    segment,
    COUNT(*)                                                AS customers,
    ROUND(SUM(monetary))                                    AS revenue_egp,
    ROUND(AVG(monetary))                                    AS avg_customer_value_egp
FROM segmented
GROUP BY segment
ORDER BY revenue_egp DESC;


-- Q17. Profitability by category: revenue, product cost, margin.
SELECT
    p.category,
    ROUND(SUM(oi.quantity * oi.unit_price * (1 - oi.discount))) AS revenue_egp,
    ROUND(SUM(oi.quantity * p.cost_price))                  AS product_cost_egp,
    ROUND(SUM(oi.quantity * oi.unit_price * (1 - oi.discount))
          - SUM(oi.quantity * p.cost_price))                AS gross_profit_egp,
    ROUND(100.0 * (SUM(oi.quantity * oi.unit_price * (1 - oi.discount))
                   - SUM(oi.quantity * p.cost_price))
          / SUM(oi.quantity * oi.unit_price * (1 - oi.discount)), 1) AS margin_pct
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
JOIN products p     ON p.product_id = oi.product_id
WHERE o.status = 'completed'
GROUP BY p.category
ORDER BY gross_profit_egp DESC;


-- Q18. Products that never sold in a completed order (LEFT JOIN).
SELECT
    p.product_name,
    p.category,
    p.list_price
FROM products p
LEFT JOIN order_items oi ON oi.product_id = p.product_id
LEFT JOIN orders o
       ON o.order_id = oi.order_id AND o.status = 'completed'
GROUP BY p.product_id, p.product_name, p.category, p.list_price
HAVING COUNT(o.order_id) = 0
ORDER BY p.category, p.product_name;
