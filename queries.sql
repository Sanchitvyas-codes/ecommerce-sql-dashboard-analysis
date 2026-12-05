-- E-commerce analysis queries (Olist schema). Written in SQLite syntax;
-- for PostgreSQL swap strftime('%Y-%m', x) -> to_char(x, 'YYYY-MM') and
-- julianday(a) - julianday(b) -> (a::date - b::date).
-- Each block starts with "-- name: <id>" so build.py can run them one by one.

-- name: q1_kpis
-- Headline KPIs for delivered orders
SELECT
    COUNT(DISTINCT o.order_id)                                   AS orders,
    ROUND(SUM(oi.price), 0)                                      AS revenue,
    ROUND(SUM(oi.price) / COUNT(DISTINCT o.order_id), 2)         AS avg_order_value,
    COUNT(DISTINCT c.customer_unique_id)                         AS unique_customers
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
JOIN customers   c  ON c.customer_id = o.customer_id
WHERE o.order_status = 'delivered';

-- name: q2_monthly_revenue_growth
-- Monthly revenue with month-over-month growth (CTE + LAG window function)
WITH monthly AS (
    SELECT strftime('%Y-%m', o.order_purchase_timestamp) AS month,
           COUNT(DISTINCT o.order_id)                    AS orders,
           ROUND(SUM(oi.price), 0)                       AS revenue
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= '2017-01-01'
      AND o.order_purchase_timestamp <  '2018-09-01'   -- full months only (data is sparse before 2017 and after Aug 2018)
    GROUP BY 1
)
SELECT month, orders, revenue,
       ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY month))
             / LAG(revenue) OVER (ORDER BY month), 1) AS mom_growth_pct
FROM monthly
ORDER BY month;

-- name: q3_top_categories
-- Revenue by product category, with share of total (running share via window)
SELECT p.product_category_name                                   AS category,
       COUNT(DISTINCT oi.order_id)                               AS orders,
       ROUND(SUM(oi.price), 0)                                   AS revenue,
       ROUND(100.0 * SUM(oi.price) / SUM(SUM(oi.price)) OVER (), 1) AS revenue_share_pct
FROM order_items oi
JOIN products p ON p.product_id = oi.product_id
JOIN orders   o ON o.order_id   = oi.order_id
WHERE o.order_status = 'delivered'
GROUP BY p.product_category_name
ORDER BY revenue DESC;

-- name: q4_delay_vs_review
-- Does late delivery hurt review scores?
SELECT CASE
           WHEN julianday(o.order_delivered_customer_date) <= julianday(o.order_estimated_delivery_date) THEN '1. On time / early'
           WHEN julianday(o.order_delivered_customer_date) - julianday(o.order_estimated_delivery_date) <= 7  THEN '2. Late 1-7 days'
           ELSE '3. Late 8+ days'
       END                         AS delivery_bucket,
       COUNT(*)                    AS reviews,
       ROUND(AVG(r.review_score), 2) AS avg_review_score,
       ROUND(100.0 * SUM(CASE WHEN r.review_score <= 2 THEN 1 ELSE 0 END) / COUNT(*), 1) AS pct_bad_reviews
FROM orders o
JOIN (SELECT order_id, AVG(review_score) AS review_score   -- a few orders have 2+ reviews: one score per order
      FROM order_reviews GROUP BY order_id) r ON r.order_id = o.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY 1
ORDER BY 1;

-- name: q5_repeat_customers
-- How many people (customer_unique_id) bought more than once?
WITH per_person AS (
    SELECT c.customer_unique_id, COUNT(DISTINCT o.order_id) AS n_orders
    FROM customers c
    JOIN orders o ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
)
SELECT CASE WHEN n_orders = 1 THEN 'One-time' ELSE 'Repeat (2+)' END AS segment,
       COUNT(*) AS customers,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_customers
FROM per_person
GROUP BY 1
ORDER BY 2 DESC;

-- name: q6_top_sellers
-- Top 10 sellers by revenue, with rank and average review (DENSE_RANK + joins)
WITH seller_stats AS (
    SELECT oi.seller_id,
           COUNT(DISTINCT oi.order_id) AS orders,
           ROUND(SUM(oi.price), 0)     AS revenue,
           ROUND(AVG(r.review_score), 2) AS avg_review
    FROM order_items oi
    JOIN orders o ON o.order_id = oi.order_id
    LEFT JOIN (SELECT order_id, AVG(review_score) AS review_score
               FROM order_reviews GROUP BY order_id) r ON r.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY oi.seller_id
)
SELECT DENSE_RANK() OVER (ORDER BY revenue DESC) AS rnk, seller_id, orders, revenue, avg_review
FROM seller_stats
ORDER BY rnk
LIMIT 10;

-- name: q7_revenue_by_state
-- Revenue by customer state
SELECT c.customer_state AS state,
       COUNT(DISTINCT o.order_id) AS orders,
       ROUND(SUM(oi.price), 0)    AS revenue
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
JOIN customers   c  ON c.customer_id = o.customer_id
WHERE o.order_status = 'delivered'
GROUP BY 1
ORDER BY revenue DESC;

-- name: q8_payment_mix
-- Payment method mix (an order can use several payment rows, e.g. card + voucher,
-- so we share by payment value rather than by row count)
SELECT p.payment_type,
       COUNT(DISTINCT p.order_id)                                  AS orders,
       ROUND(SUM(p.payment_value), 0)                              AS payment_value,
       ROUND(100.0 * SUM(p.payment_value) / SUM(SUM(p.payment_value)) OVER (), 1) AS pct_of_value
FROM order_payments p
JOIN orders o ON o.order_id = p.order_id
WHERE o.order_status = 'delivered'
GROUP BY p.payment_type
ORDER BY payment_value DESC;

-- name: q9_review_distribution
-- Share of 1-5 star reviews on delivered orders
SELECT r.review_score AS stars,
       COUNT(*) AS reviews,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct
FROM order_reviews r
JOIN orders o ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
GROUP BY r.review_score
ORDER BY r.review_score;

-- name: q10_delivery_stats
-- Overall delivery performance and satisfaction
SELECT ROUND(AVG(julianday(o.order_delivered_customer_date) - julianday(o.order_purchase_timestamp)), 1) AS avg_delivery_days,
       ROUND(AVG(julianday(o.order_estimated_delivery_date)  - julianday(o.order_purchase_timestamp)), 1) AS avg_promised_days,
       ROUND(100.0 * SUM(CASE WHEN julianday(o.order_delivered_customer_date) <= julianday(o.order_estimated_delivery_date) THEN 1 ELSE 0 END) / COUNT(*), 1) AS on_time_pct,
       (SELECT ROUND(AVG(r.review_score), 2) FROM order_reviews r JOIN orders o2 ON o2.order_id = r.order_id WHERE o2.order_status = 'delivered') AS avg_review
FROM orders o
WHERE o.order_status = 'delivered' AND o.order_delivered_customer_date IS NOT NULL;

-- name: q11_orders_by_weekday
-- When do customers buy? (0 = Sunday)
SELECT CAST(strftime('%w', o.order_purchase_timestamp) AS INTEGER) AS dow,
       COUNT(DISTINCT o.order_id) AS orders,
       ROUND(SUM(oi.price), 0)    AS revenue
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_status = 'delivered'
GROUP BY 1
ORDER BY 1;

-- name: q12_state_delivery
-- Delivery speed and lateness by top-10 revenue states
WITH order_rev AS (SELECT order_id, SUM(price) AS revenue FROM order_items GROUP BY order_id),
per_order AS (
    SELECT o.order_id, c.customer_state AS state, orv.revenue,
           julianday(o.order_delivered_customer_date) - julianday(o.order_purchase_timestamp) AS days,
           CASE WHEN julianday(o.order_delivered_customer_date) > julianday(o.order_estimated_delivery_date) THEN 1 ELSE 0 END AS late
    FROM orders o
    JOIN customers c  ON c.customer_id = o.customer_id
    JOIN order_rev orv ON orv.order_id = o.order_id
    WHERE o.order_status = 'delivered' AND o.order_delivered_customer_date IS NOT NULL
)
SELECT state,
       COUNT(*)                         AS orders,
       ROUND(SUM(revenue), 0)           AS revenue,
       ROUND(AVG(days), 1)              AS avg_delivery_days,
       ROUND(100.0 * AVG(late), 1)      AS late_pct
FROM per_order
GROUP BY state
ORDER BY revenue DESC
LIMIT 10;

-- name: q13_category_detail
-- Top-10 categories: revenue, average item price, review score, freight burden
WITH order_review AS (SELECT order_id, AVG(review_score) AS score FROM order_reviews GROUP BY order_id)
SELECT p.product_category_name                           AS category,
       ROUND(SUM(oi.price), 0)                           AS revenue,
       COUNT(DISTINCT oi.order_id)                       AS orders,
       ROUND(AVG(oi.price), 1)                           AS avg_item_price,
       ROUND(AVG(r.score), 2)                            AS avg_review,
       ROUND(100.0 * SUM(oi.freight_value) / SUM(oi.price), 1) AS freight_pct_of_price
FROM order_items oi
JOIN products p ON p.product_id = oi.product_id
JOIN orders   o ON o.order_id   = oi.order_id
LEFT JOIN order_review r ON r.order_id = oi.order_id
WHERE o.order_status = 'delivered'
GROUP BY p.product_category_name
ORDER BY revenue DESC
LIMIT 10;
