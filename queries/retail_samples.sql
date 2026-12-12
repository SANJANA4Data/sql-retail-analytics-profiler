-- Sample Retail Analytics Queries

-- 1. Daily sales performance by store and department
SELECT
    s.store_id,
    s.store_name,
    d.department_name,
    t.transaction_date,
    COUNT(DISTINCT t.transaction_id) AS total_transactions,
    SUM(t.quantity) AS units_sold,
    SUM(t.total_amount) AS gross_sales,
    SUM(t.total_amount - t.cost_amount) AS gross_profit,
    ROUND(SUM(t.total_amount - t.cost_amount) / NULLIF(SUM(t.total_amount), 0) * 100, 2) AS profit_margin_pct
FROM transactions t
JOIN stores s ON t.store_id = s.store_id
JOIN products p ON t.product_id = p.product_id
JOIN departments d ON p.department_id = d.department_id
WHERE t.transaction_date >= '2026-01-01' AND t.status = 'COMPLETED'
GROUP BY s.store_id, s.store_name, d.department_name, t.transaction_date
ORDER BY gross_sales DESC;

-- 2. Customer RFM segmentation
SELECT
    customer_id,
    MAX(transaction_date) AS last_purchase_date,
    COUNT(DISTINCT transaction_id) AS order_frequency,
    SUM(total_amount) AS monetary_value,
    NTILE(5) OVER (ORDER BY MAX(transaction_date)) AS recency_score,
    NTILE(5) OVER (ORDER BY COUNT(DISTINCT transaction_id)) AS frequency_score,
    NTILE(5) OVER (ORDER BY SUM(total_amount)) AS monetary_score
FROM transactions
WHERE transaction_date >= DATEADD(year, -1, '2026-12-01')
GROUP BY customer_id;

-- 3. Slow-moving inventory alert
SELECT
    p.product_id,
    p.product_name,
    p.sku,
    i.current_stock,
    COALESCE(SUM(t.quantity), 0) AS units_sold_last_90d,
    ROUND(i.current_stock / NULLIF(COALESCE(SUM(t.quantity), 0) / 90.0, 0), 1) AS days_of_supply
FROM inventory i
JOIN products p ON i.product_id = p.product_id
LEFT JOIN transactions t ON p.product_id = t.product_id
    AND t.transaction_date >= DATEADD(day, -90, '2026-12-01')
GROUP BY p.product_id, p.product_name, p.sku, i.current_stock
HAVING i.current_stock > 50 AND COALESCE(SUM(t.quantity), 0) < 10
ORDER BY days_of_supply DESC
LIMIT 50;

-- 4. Basket size analysis by day of week
SELECT
    DAYNAME(transaction_date) AS day_of_week,
    COUNT(DISTINCT transaction_id) AS total_baskets,
    ROUND(AVG(item_count), 2) AS avg_items_per_basket,
    ROUND(AVG(total_amount), 2) AS avg_basket_value
FROM (
    SELECT
        transaction_id,
        transaction_date,
        COUNT(product_id) AS item_count,
        SUM(total_amount) AS total_amount
    FROM transactions
    WHERE transaction_date >= '2026-06-01'
    GROUP BY transaction_id, transaction_date
) sub
GROUP BY DAYNAME(transaction_date)
ORDER BY avg_basket_value DESC;
