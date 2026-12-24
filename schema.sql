-- ============================================================
-- Retail Sales Analysis — database schema (SQLite)
-- Author: Rawan Alaa
--
-- Four tables model a small Egyptian retail business:
--   customers   -> who buys
--   products    -> what is sold
--   orders      -> one row per checkout (header)
--   order_items -> one row per product line inside an order
--
-- Revenue for a line is always:
--   quantity * unit_price * (1 - discount)
-- All money values are in Egyptian pounds (EGP).
-- ============================================================

PRAGMA foreign_keys = ON;

DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS customers;

CREATE TABLE customers (
    customer_id  INTEGER PRIMARY KEY,
    first_name   TEXT NOT NULL,
    last_name    TEXT NOT NULL,
    email        TEXT NOT NULL UNIQUE,
    city         TEXT NOT NULL,
    signup_date  DATE NOT NULL
);

CREATE TABLE products (
    product_id   INTEGER PRIMARY KEY,
    product_name TEXT NOT NULL,
    category     TEXT NOT NULL,
    list_price   REAL NOT NULL CHECK (list_price > 0),
    cost_price   REAL NOT NULL CHECK (cost_price >= 0)
);

CREATE TABLE orders (
    order_id     INTEGER PRIMARY KEY,
    customer_id  INTEGER NOT NULL REFERENCES customers (customer_id),
    order_date   DATE NOT NULL,
    status       TEXT NOT NULL CHECK (status IN ('completed', 'cancelled', 'returned')),
    channel      TEXT NOT NULL CHECK (channel IN ('online', 'store'))
);

CREATE TABLE order_items (
    order_item_id INTEGER PRIMARY KEY,
    order_id      INTEGER NOT NULL REFERENCES orders (order_id),
    product_id    INTEGER NOT NULL REFERENCES products (product_id),
    quantity      INTEGER NOT NULL CHECK (quantity > 0),
    unit_price    REAL NOT NULL CHECK (unit_price > 0),
    discount      REAL NOT NULL DEFAULT 0 CHECK (discount >= 0 AND discount < 1),
    UNIQUE (order_id, product_id)
);

-- Helpful indexes for the analysis queries
CREATE INDEX idx_orders_customer   ON orders (customer_id);
CREATE INDEX idx_orders_date       ON orders (order_date);
CREATE INDEX idx_items_order       ON order_items (order_id);
CREATE INDEX idx_items_product     ON order_items (product_id);
