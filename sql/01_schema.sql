-- 3NF Normalized Retail Schema with Constraints
-- Version: 1.0
-- Created: 2026-12-12

PRAGMA foreign_keys = ON;

-- Drop existing tables if they exist (for clean re-runs)
DROP TABLE IF EXISTS transaction_items;
DROP TABLE IF EXISTS transactions;
DROP TABLE IF EXISTS inventory;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS categories;
DROP TABLE IF EXISTS departments;
DROP TABLE IF EXISTS stores;
DROP TABLE IF EXISTS regions;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS customer_segments;

-- ============================================================================
-- Reference/Dimension Tables
-- ============================================================================

CREATE TABLE regions (
    region_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    region_code   TEXT NOT NULL UNIQUE CHECK (length(region_code) BETWEEN 2 AND 3),
    region_name   TEXT NOT NULL UNIQUE,
    country       TEXT NOT NULL DEFAULT 'USA',
    created_at    TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE stores (
    store_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    store_code    TEXT NOT NULL UNIQUE CHECK (length(store_code) BETWEEN 5 AND 8),
    store_name    TEXT NOT NULL,
    region_id     INTEGER NOT NULL REFERENCES regions(region_id) ON DELETE RESTRICT,
    address       TEXT,
    city          TEXT,
    state         TEXT CHECK (length(state) = 2),
    zip_code      TEXT CHECK (length(zip_code) BETWEEN 5 AND 10),
    phone         TEXT,
    opened_date   TEXT NOT NULL,
    closed_date   TEXT,
    is_active     INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at    TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at    TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE departments (
    department_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    department_code TEXT NOT NULL UNIQUE CHECK (length(department_code) BETWEEN 3 AND 4),
    department_name TEXT NOT NULL UNIQUE,
    description     TEXT,
    created_at      TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE categories (
    category_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    category_code   TEXT NOT NULL UNIQUE CHECK (length(category_code) = 5),
    category_name   TEXT NOT NULL UNIQUE,
    department_id   INTEGER NOT NULL REFERENCES departments(department_id) ON DELETE RESTRICT,
    description     TEXT,
    created_at      TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE customer_segments (
    segment_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    segment_code   TEXT NOT NULL UNIQUE CHECK (length(segment_code) = 3),
    segment_name   TEXT NOT NULL UNIQUE,
    description    TEXT,
    created_at     TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE customers (
    customer_id       INTEGER PRIMARY KEY AUTOINCREMENT,
    customer_code     TEXT NOT NULL UNIQUE CHECK (length(customer_code) BETWEEN 8 AND 12),
    first_name        TEXT NOT NULL,
    last_name         TEXT NOT NULL,
    email             TEXT UNIQUE,
    phone             TEXT,
    date_of_birth     TEXT,
    gender            TEXT CHECK (gender IN ('M', 'F', 'O', 'U')),
    segment_id        INTEGER REFERENCES customer_segments(segment_id) ON DELETE SET NULL,
    registration_date TEXT NOT NULL,
    last_active_date  TEXT,
    is_active         INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at        TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at        TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE products (
    product_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    product_code    TEXT NOT NULL UNIQUE CHECK (length(product_code) = 12),
    sku             TEXT NOT NULL UNIQUE,
    product_name    TEXT NOT NULL,
    category_id     INTEGER NOT NULL REFERENCES categories(category_id) ON DELETE RESTRICT,
    brand           TEXT,
    unit_cost       REAL NOT NULL CHECK (unit_cost >= 0),
    unit_price      REAL NOT NULL CHECK (unit_price >= 0),
    weight_kg       REAL,
    dimensions_cm   TEXT,
    is_active       INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    launch_date     TEXT NOT NULL,
    discontinued_date TEXT,
    created_at      TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at      TEXT NOT NULL DEFAULT (datetime('now'))
);

-- ============================================================================
-- Fact Tables
-- ============================================================================

CREATE TABLE inventory (
    inventory_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    product_id       INTEGER NOT NULL REFERENCES products(product_id) ON DELETE RESTRICT,
    store_id         INTEGER NOT NULL REFERENCES stores(store_id) ON DELETE RESTRICT,
    quantity_on_hand INTEGER NOT NULL DEFAULT 0 CHECK (quantity_on_hand >= 0),
    quantity_reserved INTEGER NOT NULL DEFAULT 0 CHECK (quantity_reserved >= 0),
    reorder_point    INTEGER NOT NULL DEFAULT 10 CHECK (reorder_point >= 0),
    reorder_quantity INTEGER NOT NULL DEFAULT 50 CHECK (reorder_quantity > 0),
    last_restocked   TEXT,
    last_counted     TEXT,
    created_at       TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at       TEXT NOT NULL DEFAULT (datetime('now')),
    UNIQUE (product_id, store_id)
);

CREATE TABLE transactions (
    transaction_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    transaction_code   TEXT NOT NULL UNIQUE CHECK (length(transaction_code) BETWEEN 12 AND 20),
    store_id           INTEGER NOT NULL REFERENCES stores(store_id) ON DELETE RESTRICT,
    customer_id        INTEGER REFERENCES customers(customer_id) ON DELETE SET NULL,
    transaction_date   TEXT NOT NULL,
    transaction_time   TEXT NOT NULL,
    transaction_type   TEXT NOT NULL CHECK (transaction_type IN ('SALE', 'RETURN', 'EXCHANGE', 'VOID')),
    status             TEXT NOT NULL DEFAULT 'COMPLETED' CHECK (status IN ('PENDING', 'COMPLETED', 'CANCELLED', 'REFUNDED')),
    payment_method     TEXT CHECK (payment_method IN ('CASH', 'CREDIT', 'DEBIT', 'GIFT_CARD', 'MOBILE', 'OTHER')),
    subtotal           REAL NOT NULL DEFAULT 0 CHECK (subtotal >= 0),
    tax_amount         REAL NOT NULL DEFAULT 0 CHECK (tax_amount >= 0),
    discount_amount    REAL NOT NULL DEFAULT 0 CHECK (discount_amount >= 0),
    total_amount       REAL NOT NULL DEFAULT 0 CHECK (total_amount >= 0),
    cost_amount        REAL NOT NULL DEFAULT 0 CHECK (cost_amount >= 0),
    created_at         TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at         TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE transaction_items (
    item_id          INTEGER PRIMARY KEY AUTOINCREMENT,
    transaction_id   INTEGER NOT NULL REFERENCES transactions(transaction_id) ON DELETE CASCADE,
    product_id       INTEGER NOT NULL REFERENCES products(product_id) ON DELETE RESTRICT,
    line_number      INTEGER NOT NULL CHECK (line_number > 0),
    quantity         INTEGER NOT NULL CHECK (quantity > 0),
    unit_price       REAL NOT NULL CHECK (unit_price >= 0),
    unit_cost        REAL NOT NULL CHECK (unit_cost >= 0),
    discount_amount  REAL NOT NULL DEFAULT 0 CHECK (discount_amount >= 0),
    tax_amount       REAL NOT NULL DEFAULT 0 CHECK (tax_amount >= 0),
    line_total       REAL NOT NULL CHECK (line_total >= 0),
    line_cost        REAL NOT NULL CHECK (line_cost >= 0),
    created_at       TEXT NOT NULL DEFAULT (datetime('now')),
    UNIQUE (transaction_id, line_number)
);

-- ============================================================================
-- Triggers for updated_at timestamps
-- ============================================================================

CREATE TRIGGER trg_stores_updated
AFTER UPDATE ON stores
FOR EACH ROW
BEGIN
    UPDATE stores SET updated_at = datetime('now') WHERE store_id = NEW.store_id;
END;

CREATE TRIGGER trg_customers_updated
AFTER UPDATE ON customers
FOR EACH ROW
BEGIN
    UPDATE customers SET updated_at = datetime('now') WHERE customer_id = NEW.customer_id;
END;

CREATE TRIGGER trg_products_updated
AFTER UPDATE ON products
FOR EACH ROW
BEGIN
    UPDATE products SET updated_at = datetime('now') WHERE product_id = NEW.product_id;
END;

CREATE TRIGGER trg_inventory_updated
AFTER UPDATE ON inventory
FOR EACH ROW
BEGIN
    UPDATE inventory SET updated_at = datetime('now') WHERE inventory_id = NEW.inventory_id;
END;

CREATE TRIGGER trg_transactions_updated
AFTER UPDATE ON transactions
FOR EACH ROW
BEGIN
    UPDATE transactions SET updated_at = datetime('now') WHERE transaction_id = NEW.transaction_id;
END;