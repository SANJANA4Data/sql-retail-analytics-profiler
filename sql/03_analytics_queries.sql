-- Retail Analytics Queries
-- Version: 1.0
-- Created: 2026-12-12
-- Includes: CTEs, Window Functions (LAG/LEAD, DENSE_RANK), Cohort/Retention Analysis

-- ============================================================================
-- 1. DAILY SALES PERFORMANCE WITH WEEK-OVER-WEEK COMPARISON
-- ============================================================================
WITH daily_sales AS (
    SELECT
        transaction_date,
        COUNT(DISTINCT transaction_id) AS transactions,
        SUM(total_amount) AS revenue,
        SUM(total_amount - cost_amount) AS profit,
        AVG(total_amount) AS avg_basket
    FROM transactions
    WHERE status = 'COMPLETED'
        AND transaction_type = 'SALE'
    GROUP BY transaction_date
),
weekly_compare AS (
    SELECT
        transaction_date,
        revenue,
        profit,
        transactions,
        LAG(revenue, 7) OVER (ORDER BY transaction_date) AS revenue_7d_ago,
        LAG(profit, 7) OVER (ORDER BY transaction_date) AS profit_7d_ago,
        LAG(transactions, 7) OVER (ORDER BY transaction_date) AS txns_7d_ago,
        LEAD(revenue, 7) OVER (ORDER BY transaction_date) AS revenue_7d_ahead
    FROM daily_sales
)
SELECT
    transaction_date,
    revenue,
    profit,
    transactions,
    revenue_7d_ago,
    ROUND((revenue - revenue_7d_ago) / NULLIF(revenue_7d_ago, 0) * 100, 2) AS wow_revenue_change_pct,
    ROUND((profit - profit_7d_ago) / NULLIF(profit_7d_ago, 0) * 100, 2) AS wow_profit_change_pct,
    ROUND((transactions - txns_7d_ago) / NULLIF(txns_7d_ago, 0) * 100, 2) AS wow_txn_change_pct
FROM weekly_compare
WHERE revenue_7d_ago IS NOT NULL
ORDER BY transaction_date DESC
LIMIT 30;

-- ============================================================================
-- 2. PRODUCT RANKING WITHIN CATEGORY (DENSE_RANK)
-- ============================================================================
WITH product_sales AS (
    SELECT
        p.product_id,
        p.sku,
        p.product_name,
        cat.category_name,
        dep.department_name,
        SUM(ti.quantity) AS units_sold,
        SUM(ti.line_total) AS revenue,
        SUM(ti.line_total - ti.line_cost) AS profit,
        COUNT(DISTINCT ti.transaction_id) AS order_count
    FROM products p
    JOIN categories cat ON p.category_id = cat.category_id
    JOIN departments dep ON cat.department_id = dep.department_id
    JOIN transaction_items ti ON p.product_id = ti.product_id
    JOIN transactions t ON ti.transaction_id = t.transaction_id
    WHERE t.status = 'COMPLETED'
        AND t.transaction_type = 'SALE'
        AND p.is_active = 1
    GROUP BY p.product_id, p.sku, p.product_name, cat.category_name, dep.department_name
),
ranked_products AS (
    SELECT
        *,
        DENSE_RANK() OVER (PARTITION BY category_name ORDER BY revenue DESC) AS revenue_rank_in_category,
        DENSE_RANK() OVER (PARTITION BY category_name ORDER BY profit DESC) AS profit_rank_in_category,
        DENSE_RANK() OVER (PARTITION BY category_name ORDER BY units_sold DESC) AS units_rank_in_category,
        DENSE_RANK() OVER (ORDER BY revenue DESC) AS overall_revenue_rank,
        ROUND(revenue / SUM(revenue) OVER (PARTITION BY category_name) * 100, 2) AS pct_of_category_revenue
    FROM product_sales
)
SELECT
    product_id,
    sku,
    product_name,
    category_name,
    department_name,
    units_sold,
    revenue,
    profit,
    order_count,
    revenue_rank_in_category,
    profit_rank_in_category,
    units_rank_in_category,
    overall_revenue_rank,
    pct_of_category_revenue
FROM ranked_products
WHERE revenue_rank_in_category <= 10
ORDER BY category_name, revenue_rank_in_category;

-- ============================================================================
-- 3. CUSTOMER COHORT RETENTION ANALYSIS
-- ============================================================================
WITH customer_first_order AS (
    SELECT
        customer_id,
        MIN(strftime('%Y-%m', transaction_date)) AS cohort_month
    FROM transactions
    WHERE status = 'COMPLETED'
        AND transaction_type = 'SALE'
        AND customer_id IS NOT NULL
    GROUP BY customer_id
),
customer_orders AS (
    SELECT
        t.customer_id,
        strftime('%Y-%m', t.transaction_date) AS order_month,
        COUNT(DISTINCT t.transaction_id) AS order_count
    FROM transactions t
    WHERE t.status = 'COMPLETED'
        AND t.transaction_type = 'SALE'
        AND t.customer_id IS NOT NULL
    GROUP BY t.customer_id, strftime('%Y-%m', t.transaction_date)
),
cohort_data AS (
    SELECT
        cfo.cohort_month,
        co.order_month,
        COUNT(DISTINCT cfo.customer_id) AS cohort_size,
        COUNT(DISTINCT co.customer_id) AS active_customers
    FROM customer_first_order cfo
    JOIN customer_orders co ON cfo.customer_id = co.customer_id
    GROUP BY cfo.cohort_month, co.order_month
),
cohort_matrix AS (
    SELECT
        cohort_month,
        order_month,
        cohort_size,
        active_customers,
        ROUND(active_customers * 100.0 / cohort_size, 1) AS retention_pct,
        (strftime('%Y', order_month) * 12 + strftime('%m', order_month))
        - (strftime('%Y', cohort_month) * 12 + strftime('%m', cohort_month)) AS month_number
    FROM cohort_data
)
SELECT
    cohort_month,
    cohort_size,
    MAX(CASE WHEN month_number = 0 THEN retention_pct END) AS month_0,
    MAX(CASE WHEN month_number = 1 THEN retention_pct END) AS month_1,
    MAX(CASE WHEN month_number = 2 THEN retention_pct END) AS month_2,
    MAX(CASE WHEN month_number = 3 THEN retention_pct END) AS month_3,
    MAX(CASE WHEN month_number = 4 THEN retention_pct END) AS month_4,
    MAX(CASE WHEN month_number = 5 THEN retention_pct END) AS month_5,
    MAX(CASE WHEN month_number = 6 THEN retention_pct END) AS month_6,
    MAX(CASE WHEN month_number = 7 THEN retention_pct END) AS month_7,
    MAX(CASE WHEN month_number = 8 THEN retention_pct END) AS month_8,
    MAX(CASE WHEN month_number = 9 THEN retention_pct END) AS month_9,
    MAX(CASE WHEN month_number = 10 THEN retention_pct END) AS month_10,
    MAX(CASE WHEN month_number = 11 THEN retention_pct END) AS month_11
FROM cohort_matrix
GROUP BY cohort_month, cohort_size
ORDER BY cohort_month DESC;

-- ============================================================================
-- 4. CUSTOMER LIFETIME VALUE (LTV) PREDICTION
-- ============================================================================
WITH customer_metrics AS (
    SELECT
        c.customer_id,
        c.customer_code,
        c.first_name || ' ' || c.last_name AS customer_name,
        c.registration_date,
        cs.segment_name,
        MIN(t.transaction_date) AS first_order_date,
        MAX(t.transaction_date) AS last_order_date,
        COUNT(DISTINCT t.transaction_id) AS total_orders,
        SUM(t.total_amount) AS total_revenue,
        AVG(t.total_amount) AS avg_order_value,
        SUM(t.total_amount - t.cost_amount) AS total_profit,
        julianday(MAX(t.transaction_date)) - julianday(MIN(t.transaction_date)) AS customer_lifespan_days,
        CASE
            WHEN julianday(MAX(t.transaction_date)) - julianday(MIN(t.transaction_date)) > 0
            THEN SUM(t.total_amount) / ((julianday(MAX(t.transaction_date)) - julianday(MIN(t.transaction_date))) / 30.0)
            ELSE SUM(t.total_amount)
        END AS monthly_revenue_rate
    FROM customers c
    LEFT JOIN customer_segments cs ON c.segment_id = cs.segment_id
    LEFT JOIN transactions t ON c.customer_id = t.customer_id
        AND t.status = 'COMPLETED'
        AND t.transaction_type = 'SALE'
    WHERE c.is_active = 1
    GROUP BY c.customer_id, c.customer_code, c.first_name, c.last_name, c.registration_date, cs.segment_name
),
ltv_calc AS (
    SELECT
        *,
        -- Predictive LTV: assume 24-month average lifespan remaining based on segment
        CASE segment_name
            WHEN 'Premium' THEN monthly_revenue_rate * 24 * 0.8
            WHEN 'Standard' THEN monthly_revenue_rate * 18 * 0.6
            WHEN 'Basic' THEN monthly_revenue_rate * 12 * 0.4
            ELSE monthly_revenue_rate * 12 * 0.5
        END AS predicted_ltv,
        -- Recency flag
        julianday('now') - julianday(last_order_date) AS days_since_last_order,
        NTILE(5) OVER (ORDER BY total_revenue DESC) AS revenue_quintile,
        NTILE(5) OVER (ORDER BY total_orders DESC) AS frequency_quintile,
        NTILE(5) OVER (ORDER BY days_since_last_order ASC) AS recency_quintile
    FROM customer_metrics
    WHERE total_orders > 0
)
SELECT
    customer_id,
    customer_code,
    customer_name,
    segment_name,
    first_order_date,
    last_order_date,
    total_orders,
    total_revenue,
    total_profit,
    avg_order_value,
    monthly_revenue_rate,
    predicted_ltv,
    days_since_last_order,
    revenue_quintile,
    frequency_quintile,
    recency_quintile,
    (revenue_quintile + frequency_quintile + recency_quintile) / 3.0 AS ltv_score
FROM ltv_calc
ORDER BY predicted_ltv DESC
LIMIT 100;

-- ============================================================================
-- 5. BASKET ANALYSIS - MARKET BASKET / AFFINITY
-- ============================================================================
WITH transaction_products AS (
    SELECT
        ti.transaction_id,
        p.product_id,
        p.product_name,
        cat.category_name
    FROM transaction_items ti
    JOIN products p ON ti.product_id = p.product_id
    JOIN categories cat ON p.category_id = cat.category_id
    JOIN transactions t ON ti.transaction_id = t.transaction_id
    WHERE t.status = 'COMPLETED'
        AND t.transaction_type = 'SALE'
),
pair_counts AS (
    SELECT
        tp1.product_id AS product_id_1,
        tp1.product_name AS product_name_1,
        tp2.product_id AS product_id_2,
        tp2.product_name AS product_name_2,
        COUNT(DISTINCT tp1.transaction_id) AS co_occurrence_count
    FROM transaction_products tp1
    JOIN transaction_products tp2 ON tp1.transaction_id = tp2.transaction_id
        AND tp1.product_id < tp2.product_id  -- Avoid duplicates and self-pairs
    GROUP BY tp1.product_id, tp1.product_name, tp2.product_id, tp2.product_name
),
product_freq AS (
    SELECT
        product_id,
        COUNT(DISTINCT transaction_id) AS purchase_count
    FROM transaction_products
    GROUP BY product_id
)
SELECT
    pc.product_name_1,
    pc.product_name_2,
    pc.co_occurrence_count,
    pf1.purchase_count AS product_1_purchases,
    pf2.purchase_count AS product_2_purchases,
    ROUND(pc.co_occurrence_count * 100.0 / pf1.purchase_count, 2) AS pct_of_1_with_2,
    ROUND(pc.co_occurrence_count * 100.0 / pf2.purchase_count, 2) AS pct_of_2_with_1,
    ROUND(
        (pc.co_occurrence_count * 1.0 / (SELECT COUNT(DISTINCT transaction_id) FROM transactions WHERE status = 'COMPLETED'))
        / ((pf1.purchase_count * 1.0 / (SELECT COUNT(DISTINCT transaction_id) FROM transactions WHERE status = 'COMPLETED'))
        * (pf2.purchase_count * 1.0 / (SELECT COUNT(DISTINCT transaction_id) FROM transactions WHERE status = 'COMPLETED'))), 4
    ) AS lift
FROM pair_counts pc
JOIN product_freq pf1 ON pc.product_id_1 = pf1.product_id
JOIN product_freq pf2 ON pc.product_id_2 = pf2.product_id
WHERE pc.co_occurrence_count >= 5
ORDER BY lift DESC, pc.co_occurrence_count DESC
LIMIT 20;

-- ============================================================================
-- 6. INVENTORY TURNOVER & STOCKOUT RISK
-- ============================================================================
WITH daily_sales_velocity AS (
    SELECT
        ti.product_id,
        SUM(ti.quantity) AS total_units_sold,
        COUNT(DISTINCT date(t.transaction_date)) AS active_selling_days,
        MIN(t.transaction_date) AS first_sale_date,
        MAX(t.transaction_date) AS last_sale_date
    FROM transaction_items ti
    JOIN transactions t ON ti.transaction_id = t.transaction_id
    WHERE t.status = 'COMPLETED'
        AND t.transaction_type = 'SALE'
    GROUP BY ti.product_id
),
inventory_status AS (
    SELECT
        p.product_id,
        p.sku,
        p.product_name,
        cat.category_name,
        p.unit_price,
        p.unit_cost,
        COALESCE(SUM(i.quantity_on_hand), 0) AS total_on_hand,
        COALESCE(SUM(i.quantity_reserved), 0) AS total_reserved,
        COALESCE(SUM(i.quantity_on_hand - i.quantity_reserved), 0) AS available_stock,
        MIN(i.reorder_point) AS reorder_point,
        COUNT(DISTINCT i.store_id) AS stores_count
    FROM products p
    JOIN categories cat ON p.category_id = cat.category_id
    LEFT JOIN inventory i ON p.product_id = i.product_id
    WHERE p.is_active = 1
    GROUP BY p.product_id, p.sku, p.product_name, cat.category_name, p.unit_price, p.unit_cost
)
SELECT
    i.product_id,
    i.sku,
    i.product_name,
    i.category_name,
    i.unit_price,
    i.unit_cost,
    i.total_on_hand,
    i.available_stock,
    i.reorder_point,
    i.stores_count,
    COALESCE(d.total_units_sold, 0) AS units_sold_30d,
    COALESCE(d.active_selling_days, 0) AS selling_days,
    ROUND(COALESCE(d.total_units_sold, 0) / NULLIF(d.active_selling_days, 0), 2) AS daily_velocity,
    ROUND(i.available_stock / NULLIF(d.total_units_sold / 30.0, 0), 1) AS days_of_supply,
    CASE
        WHEN i.available_stock <= 0 THEN 'STOCKOUT'
        WHEN i.available_stock <= i.reorder_point THEN 'REORDER_NEEDED'
        WHEN COALESCE(d.total_units_sold, 0) = 0 AND i.total_on_hand > 0 THEN 'DEAD_STOCK'
        WHEN ROUND(i.available_stock / NULLIF(d.total_units_sold / 30.0, 0), 1) > 180 THEN 'OVERSTOCKED'
        ELSE 'HEALTHY'
    END AS inventory_status,
    ROUND(i.total_on_hand * i.unit_cost, 2) AS inventory_value_at_cost,
    ROUND(i.available_stock * i.unit_price, 2) AS potential_revenue
FROM inventory_status i
LEFT JOIN daily_sales_velocity d ON i.product_id = d.product_id
ORDER BY
    CASE
        WHEN i.available_stock <= 0 THEN 1
        WHEN i.available_stock <= i.reorder_point THEN 2
        WHEN COALESCE(d.total_units_sold, 0) = 0 AND i.total_on_hand > 0 THEN 3
        WHEN ROUND(i.available_stock / NULLIF(d.total_units_sold / 30.0, 0), 1) > 180 THEN 4
        ELSE 5
    END,
    i.available_stock / NULLIF(d.total_units_sold / 30.0, 0) ASC;

-- ============================================================================
-- 7. STORE PERFORMANCE WITH YEAR-OVER-YEAR GROWTH
-- ============================================================================
WITH monthly_store_sales AS (
    SELECT
        s.store_id,
        s.store_code,
        s.store_name,
        r.region_name,
        strftime('%Y-%m', t.transaction_date) AS sales_month,
        SUM(t.total_amount) AS monthly_revenue,
        SUM(t.total_amount - t.cost_amount) AS monthly_profit,
        COUNT(DISTINCT t.transaction_id) AS monthly_transactions,
        COUNT(DISTINCT t.customer_id) AS monthly_customers
    FROM stores s
    JOIN regions r ON s.region_id = r.region_id
    JOIN transactions t ON s.store_id = t.store_id
    WHERE t.status = 'COMPLETED'
        AND t.transaction_type = 'SALE'
        AND s.is_active = 1
    GROUP BY s.store_id, s.store_code, s.store_name, r.region_name, strftime('%Y-%m', t.transaction_date)
),
yoy_growth AS (
    SELECT
        store_id,
        store_code,
        store_name,
        region_name,
        sales_month,
        monthly_revenue,
        monthly_profit,
        monthly_transactions,
        monthly_customers,
        LAG(monthly_revenue, 12) OVER (PARTITION BY store_id ORDER BY sales_month) AS revenue_yoy,
        LAG(monthly_profit, 12) OVER (PARTITION BY store_id ORDER BY sales_month) AS profit_yoy,
        LAG(monthly_transactions, 12) OVER (PARTITION BY store_id ORDER BY sales_month) AS txns_yoy
    FROM monthly_store_sales
)
SELECT
    store_code,
    store_name,
    region_name,
    sales_month,
    monthly_revenue,
    monthly_profit,
    ROUND(monthly_profit / NULLIF(monthly_revenue, 0) * 100, 2) AS profit_margin_pct,
    monthly_transactions,
    monthly_customers,
    revenue_yoy,
    ROUND((monthly_revenue - revenue_yoy) / NULLIF(revenue_yoy, 0) * 100, 2) AS revenue_yoy_growth_pct,
    ROUND((monthly_profit - profit_yoy) / NULLIF(profit_yoy, 0) * 100, 2) AS profit_yoy_growth_pct,
    ROUND((monthly_transactions - txns_yoy) / NULLIF(txns_yoy, 0) * 100, 2) AS txns_yoy_growth_pct
FROM yoy_growth
WHERE revenue_yoy IS NOT NULL
ORDER BY store_code, sales_month;

-- ============================================================================
-- 8. CUSTOMER PURCHASE SEQUENCES (LAG/LEAD)
-- ============================================================================
WITH customer_orders AS (
    SELECT
        t.customer_id,
        t.transaction_id,
        t.transaction_date,
        t.total_amount,
        ROW_NUMBER() OVER (PARTITION BY t.customer_id ORDER BY t.transaction_date) AS order_seq,
        LAG(t.transaction_date) OVER (PARTITION BY t.customer_id ORDER BY t.transaction_date) AS prev_order_date,
        LEAD(t.transaction_date) OVER (PARTITION BY t.customer_id ORDER BY t.transaction_date) AS next_order_date,
        LAG(t.total_amount) OVER (PARTITION BY t.customer_id ORDER BY t.transaction_date) AS prev_order_amount,
        DENSE_RANK() OVER (PARTITION BY t.customer_id ORDER BY t.transaction_date) AS order_rank
    FROM transactions t
    WHERE t.status = 'COMPLETED'
        AND t.transaction_type = 'SALE'
        AND t.customer_id IS NOT NULL
),
order_intervals AS (
    SELECT
        *,
        julianday(transaction_date) - julianday(prev_order_date) AS days_between_orders,
        total_amount - COALESCE(prev_order_amount, 0) AS order_value_change
    FROM customer_orders
)
SELECT
    customer_id,
    order_seq,
    transaction_date,
    total_amount,
    prev_order_date,
    days_between_orders,
    prev_order_amount,
    order_value_change,
    CASE
        WHEN order_seq = 1 THEN 'First Order'
        WHEN days_between_orders <= 7 THEN 'Weekly Shopper'
        WHEN days_between_orders <= 30 THEN 'Monthly Shopper'
        WHEN days_between_orders <= 90 THEN 'Quarterly Shopper'
        ELSE 'Occasional Shopper'
    END AS shopper_type
FROM order_intervals
WHERE customer_id IN (
    SELECT customer_id
    FROM customer_orders
    GROUP BY customer_id
    HAVING COUNT(*) >= 3
)
ORDER BY customer_id, order_seq;