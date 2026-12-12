-- Retail Analytics Views
-- Version: 1.0
-- Created: 2026-12-12

-- ============================================================================
-- Customer-Level Views
-- ============================================================================

-- Customer lifetime value and RFM metrics
CREATE VIEW v_customer_rfm AS
WITH customer_orders AS (
    SELECT
        c.customer_id,
        c.customer_code,
        c.first_name || ' ' || c.last_name AS customer_name,
        c.registration_date,
        c.segment_id,
        cs.segment_name,
        MAX(t.transaction_date) AS last_purchase_date,
        COUNT(DISTINCT t.transaction_id) AS order_frequency,
        SUM(t.total_amount) AS monetary_value,
        julianday('now') - julianday(MAX(t.transaction_date)) AS days_since_last_order,
        julianday(MAX(t.transaction_date)) - julianday(MIN(t.transaction_date)) AS customer_lifespan_days
    FROM customers c
    LEFT JOIN customer_segments cs ON c.segment_id = cs.segment_id
    LEFT JOIN transactions t ON c.customer_id = t.customer_id
        AND t.status = 'COMPLETED'
        AND t.transaction_type = 'SALE'
    WHERE c.is_active = 1
    GROUP BY c.customer_id, c.customer_code, c.first_name, c.last_name, c.registration_date, c.segment_id, cs.segment_name
),
rfm_scored AS (
    SELECT
        *,
        NTILE(5) OVER (ORDER BY days_since_last_order ASC) AS recency_score,
        NTILE(5) OVER (ORDER BY order_frequency DESC) AS frequency_score,
        NTILE(5) OVER (ORDER BY monetary_value DESC) AS monetary_score
    FROM customer_orders
)
SELECT
    customer_id,
    customer_code,
    customer_name,
    segment_name,
    last_purchase_date,
    order_frequency,
    monetary_value,
    days_since_last_order,
    customer_lifespan_days,
    recency_score,
    frequency_score,
    monetary_score,
    recency_score + frequency_score + monetary_score AS rfm_score,
    CASE
        WHEN recency_score >= 4 AND frequency_score >= 4 AND monetary_score >= 4 THEN 'Champions'
        WHEN recency_score >= 3 AND frequency_score >= 3 AND monetary_score >= 3 THEN 'Loyal Customers'
        WHEN recency_score >= 4 AND frequency_score <= 2 THEN 'New Customers'
        WHEN recency_score <= 2 AND frequency_score >= 3 THEN 'At Risk'
        WHEN recency_score <= 2 AND frequency_score <= 2 AND monetary_score <= 2 THEN 'Lost'
        ELSE 'Others'
    END AS customer_segment
FROM rfm_scored;

-- ============================================================================
-- Product/Inventory Views
-- ============================================================================

-- Product performance with inventory status
CREATE VIEW v_product_performance AS
WITH sales_agg AS (
    SELECT
        p.product_id,
        p.product_code,
        p.sku,
        p.product_name,
        p.category_id,
        cat.category_name,
        p.unit_price,
        p.unit_cost,
        p.unit_price - p.unit_cost AS unit_margin,
        SUM(ti.quantity) AS total_units_sold,
        SUM(ti.line_total) AS total_revenue,
        SUM(ti.line_cost) AS total_cost,
        SUM(ti.line_total - ti.line_cost) AS total_profit,
        COUNT(DISTINCT ti.transaction_id) AS order_count,
        AVG(ti.line_total / ti.quantity) AS avg_selling_price
    FROM products p
    JOIN categories cat ON p.category_id = cat.category_id
    JOIN transaction_items ti ON p.product_id = ti.product_id
    JOIN transactions t ON ti.transaction_id = t.transaction_id
    WHERE t.status = 'COMPLETED'
        AND t.transaction_type = 'SALE'
        AND p.is_active = 1
    GROUP BY p.product_id, p.product_code, p.sku, p.product_name, p.category_id, cat.category_name,
             p.unit_price, p.unit_cost
),
inventory_agg AS (
    SELECT
        product_id,
        SUM(quantity_on_hand) AS total_on_hand,
        SUM(quantity_reserved) AS total_reserved,
        SUM(quantity_on_hand - quantity_reserved) AS available_stock,
        MIN(reorder_point) AS reorder_point,
        COUNT(DISTINCT store_id) AS stores_stocked
    FROM inventory
    GROUP BY product_id
)
SELECT
    s.*,
    i.total_on_hand,
    i.total_reserved,
    i.available_stock,
    i.reorder_point,
    i.stores_stocked,
    CASE
        WHEN i.available_stock <= 0 THEN 'OUT_OF_STOCK'
        WHEN i.available_stock <= i.reorder_point THEN 'LOW_STOCK'
        WHEN i.total_on_hand = 0 THEN 'DISCONTINUED'
        ELSE 'IN_STOCK'
    END AS stock_status,
    ROUND(i.available_stock / NULLIF(s.total_units_sold / 30.0, 0), 1) AS days_of_supply
FROM sales_agg s
LEFT JOIN inventory_agg i ON s.product_id = i.product_id;

-- Slow-moving inventory view
CREATE VIEW v_slow_moving_inventory AS
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    cat.category_name,
    i.total_on_hand,
    i.available_stock,
    i.days_of_supply,
    i.total_revenue,
    i.total_profit
FROM v_product_performance i
JOIN products p ON i.product_id = p.product_id
JOIN categories cat ON p.category_id = cat.category_id
WHERE i.days_of_supply > 90 OR (i.days_of_supply IS NULL AND i.total_on_hand > 0)
ORDER BY i.days_of_supply DESC NULLS LAST;

-- ============================================================================
-- Store/Regional Views
-- ============================================================================

-- Store performance summary
CREATE VIEW v_store_performance AS
WITH store_sales AS (
    SELECT
        s.store_id,
        s.store_code,
        s.store_name,
        s.region_id,
        r.region_name,
        COUNT(DISTINCT t.transaction_id) AS total_transactions,
        COUNT(DISTINCT t.customer_id) AS unique_customers,
        SUM(t.total_amount) AS gross_sales,
        SUM(t.total_amount - t.cost_amount) AS gross_profit,
        AVG(t.total_amount) AS avg_basket_value,
        SUM(t.quantity) AS total_units_sold,
        MIN(t.transaction_date) AS first_sale_date,
        MAX(t.transaction_date) AS last_sale_date
    FROM stores s
    JOIN regions r ON s.region_id = r.region_id
    LEFT JOIN transactions t ON s.store_id = t.store_id
        AND t.status = 'COMPLETED'
        AND t.transaction_type = 'SALE'
    WHERE s.is_active = 1
    GROUP BY s.store_id, s.store_code, s.store_name, s.region_id, r.region_name
)
SELECT
    *,
    ROUND(gross_profit / NULLIF(gross_sales, 0) * 100, 2) AS profit_margin_pct,
    ROUND(gross_sales / NULLIF(total_transactions, 0), 2) AS sales_per_transaction,
    ROUND(gross_profit / NULLIF(total_transactions, 0), 2) AS profit_per_transaction
FROM store_sales;

-- Regional performance
CREATE VIEW v_regional_performance AS
SELECT
    r.region_id,
    r.region_code,
    r.region_name,
    COUNT(DISTINCT s.store_id) AS store_count,
    SUM(sp.total_transactions) AS total_transactions,
    SUM(sp.unique_customers) AS unique_customers,
    SUM(sp.gross_sales) AS gross_sales,
    SUM(sp.gross_profit) AS gross_profit,
    ROUND(SUM(sp.gross_profit) / NULLIF(SUM(sp.gross_sales), 0) * 100, 2) AS profit_margin_pct,
    ROUND(SUM(sp.gross_sales) / NULLIF(COUNT(DISTINCT s.store_id), 0), 2) AS sales_per_store
FROM regions r
JOIN stores s ON r.region_id = s.region_id
JOIN v_store_performance sp ON s.store_id = sp.store_id
WHERE s.is_active = 1
GROUP BY r.region_id, r.region_code, r.region_name;

-- ============================================================================
-- Time-Series Views
-- ============================================================================

-- Daily sales trend
CREATE VIEW v_daily_sales AS
SELECT
    transaction_date,
    COUNT(DISTINCT transaction_id) AS transaction_count,
    COUNT(DISTINCT customer_id) AS customer_count,
    SUM(total_amount) AS gross_sales,
    SUM(total_amount - cost_amount) AS gross_profit,
    SUM(quantity) AS units_sold,
    AVG(total_amount) AS avg_basket_value
FROM transactions
WHERE status = 'COMPLETED'
    AND transaction_type = 'SALE'
GROUP BY transaction_date
ORDER BY transaction_date;

-- Weekly sales with YoY comparison
CREATE VIEW v_weekly_sales AS
WITH weekly AS (
    SELECT
        strftime('%Y-%W', transaction_date) AS year_week,
        MIN(transaction_date) AS week_start,
        MAX(transaction_date) AS week_end,
        COUNT(DISTINCT transaction_id) AS transaction_count,
        SUM(total_amount) AS gross_sales,
        SUM(total_amount - cost_amount) AS gross_profit
    FROM transactions
    WHERE status = 'COMPLETED'
        AND transaction_type = 'SALE'
    GROUP BY strftime('%Y-%W', transaction_date)
)
SELECT
    year_week,
    week_start,
    week_end,
    transaction_count,
    gross_sales,
    gross_profit,
    LAG(gross_sales, 52) OVER (ORDER BY week_start) AS gross_sales_yoy,
    ROUND(
        (gross_sales - LAG(gross_sales, 52) OVER (ORDER BY week_start))
        / NULLIF(LAG(gross_sales, 52) OVER (ORDER BY week_start), 0) * 100, 2
    ) AS yoy_growth_pct
FROM weekly
ORDER BY week_start;

-- ============================================================================
-- Transaction Detail Views
-- ============================================================================

-- Transaction items with full product/customer context
CREATE VIEW v_transaction_detail AS
SELECT
    t.transaction_id,
    t.transaction_code,
    t.transaction_date,
    t.transaction_time,
    t.store_id,
    s.store_name,
    t.customer_id,
    c.customer_code,
    c.first_name || ' ' || c.last_name AS customer_name,
    t.transaction_type,
    t.status,
    t.payment_method,
    t.subtotal,
    t.tax_amount,
    t.discount_amount,
    t.total_amount,
    t.cost_amount,
    ti.line_number,
    ti.product_id,
    p.sku,
    p.product_name,
    cat.category_name,
    dep.department_name,
    ti.quantity,
    ti.unit_price,
    ti.unit_cost,
    ti.discount_amount AS line_discount,
    ti.tax_amount AS line_tax,
    ti.line_total,
    ti.line_cost,
    ti.line_total - ti.line_cost AS line_profit
FROM transactions t
JOIN stores s ON t.store_id = s.store_id
LEFT JOIN customers c ON t.customer_id = c.customer_id
JOIN transaction_items ti ON t.transaction_id = ti.transaction_id
JOIN products p ON ti.product_id = p.product_id
JOIN categories cat ON p.category_id = cat.category_id
JOIN departments dep ON cat.department_id = dep.department_id
WHERE t.status = 'COMPLETED';