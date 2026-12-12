-- Performance Indexes for Retail Analytics
-- Version: 1.0
-- Created: 2026-12-12
-- Apply AFTER schema creation and data loading

-- ============================================================================
-- Transactions Table Indexes
-- ============================================================================

-- Primary query patterns: date range + store + status
CREATE INDEX idx_transactions_date_store_status
ON transactions (transaction_date, store_id, status);

-- Customer order history lookups
CREATE INDEX idx_transactions_customer_date
ON transactions (customer_id, transaction_date)
WHERE customer_id IS NOT NULL;

-- Status filtering (very common)
CREATE INDEX idx_transactions_status_type
ON transactions (status, transaction_type);

-- Payment method analysis
CREATE INDEX idx_transactions_payment_method
ON transactions (payment_method)
WHERE payment_method IS NOT NULL;

-- ============================================================================
-- Transaction Items Indexes
-- ============================================================================

-- Join with transactions (FK)
CREATE INDEX idx_transaction_items_transaction
ON transaction_items (transaction_id);

-- Product sales analysis
CREATE INDEX idx_transaction_items_product
ON transaction_items (product_id);

-- Composite for product + date analysis (via join)
CREATE INDEX idx_transaction_items_product_quantity
ON transaction_items (product_id, quantity);

-- ============================================================================
-- Inventory Indexes
-- ============================================================================

-- Stock lookups by product/store
CREATE INDEX idx_inventory_product_store
ON inventory (product_id, store_id);

-- Low stock alerts
CREATE INDEX idx_inventory_low_stock
ON inventory (store_id, quantity_on_hand, reorder_point)
WHERE quantity_on_hand <= reorder_point;

-- Reorder analysis
CREATE INDEX idx_inventory_reorder
ON inventory (product_id, reorder_point, quantity_on_hand);

-- ============================================================================
-- Products Indexes
-- ============================================================================

-- Category browsing
CREATE INDEX idx_products_category
ON products (category_id, is_active)
WHERE is_active = 1;

-- Brand analysis
CREATE INDEX idx_products_brand
ON products (brand, is_active)
WHERE is_active = 1 AND brand IS NOT NULL;

-- SKU lookups (exact match)
CREATE INDEX idx_products_sku
ON products (sku);

-- Price range queries
CREATE INDEX idx_products_price
ON products (unit_price, is_active)
WHERE is_active = 1;

-- ============================================================================
-- Customers Indexes
-- ============================================================================

-- Segment analysis
CREATE INDEX idx_customers_segment
ON customers (segment_id, is_active)
WHERE is_active = 1;

-- Registration cohort analysis
CREATE INDEX idx_customers_registration
ON customers (registration_date, is_active)
WHERE is_active = 1;

-- Email lookup (unique constraint already exists)
-- Name search (for customer service)
CREATE INDEX idx_customers_name
ON customers (last_name, first_name);

-- ============================================================================
-- Stores Indexes
-- ============================================================================

-- Region hierarchy
CREATE INDEX idx_stores_region
ON stores (region_id, is_active)
WHERE is_active = 1;

-- Active store list
CREATE INDEX idx_stores_active
ON stores (is_active, store_code);

-- ============================================================================
-- Categories/Departments Indexes
-- ============================================================================

-- Department -> Category hierarchy
CREATE INDEX idx_categories_department
ON categories (department_id);

-- ============================================================================
-- Composite/Covering Indexes for Common Analytics Queries
-- ============================================================================

-- Sales by store + date (covers store performance queries)
CREATE INDEX idx_transactions_store_date_cover
ON transactions (store_id, transaction_date, status, total_amount, cost_amount)
WHERE status = 'COMPLETED' AND transaction_type = 'SALE';

-- Customer purchase history (covers cohort/retention queries)
CREATE INDEX idx_transactions_customer_date_cover
ON transactions (customer_id, transaction_date, transaction_id, total_amount, status, transaction_type)
WHERE customer_id IS NOT NULL AND status = 'COMPLETED' AND transaction_type = 'SALE';

-- Product sales velocity (covers inventory turnover)
CREATE INDEX idx_transaction_items_product_cover
ON transaction_items (product_id, transaction_id, quantity, line_total, line_cost);

-- Daily sales aggregation (covers time-series views)
CREATE INDEX idx_transactions_daily_agg
ON transactions (transaction_date, status, transaction_type, total_amount, cost_amount)
WHERE status = 'COMPLETED' AND transaction_type = 'SALE';

-- ============================================================================
-- Partial/Filtered Indexes for Specific Query Patterns
-- ============================================================================

-- High-value transactions for fraud/analysis
CREATE INDEX idx_transactions_high_value
ON transactions (total_amount DESC, transaction_date, customer_id)
WHERE total_amount > 500;

-- Returns analysis
CREATE INDEX idx_transactions_returns
ON transactions (transaction_type, transaction_date, store_id, customer_id)
WHERE transaction_type IN ('RETURN', 'EXCHANGE', 'VOID');

-- ============================================================================
-- Index Maintenance / Statistics
-- ============================================================================

-- Update query planner statistics after index creation
ANALYZE;

-- ============================================================================
-- Verify Indexes
-- ============================================================================

-- List all indexes
-- SELECT name, tbl_name, sql FROM sqlite_master WHERE type = 'index' AND name NOT LIKE 'sqlite_%' ORDER BY tbl_name, name;