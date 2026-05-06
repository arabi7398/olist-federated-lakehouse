-- =============================================================================
-- Olist Star Schema DDL — PostgreSQL-compatible (Redshift mock)
-- For real Redshift: uncomment DISTKEY/SORTKEY lines, remove IF NOT EXISTS
-- =============================================================================

-- ─── Staging Schema ─────────────────────────────────────────────────────────
CREATE SCHEMA IF NOT EXISTS staging;

-- ─── Dimension: Date ────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS dim_date (
    date_key        INTEGER     PRIMARY KEY,
    full_date       DATE        NOT NULL,
    day_of_month    SMALLINT    NOT NULL,
    day_of_week     SMALLINT    NOT NULL,
    day_name        VARCHAR(10) NOT NULL,
    week_of_year    SMALLINT    NOT NULL,
    month_num       SMALLINT    NOT NULL,
    month_name      VARCHAR(10) NOT NULL,
    quarter         SMALLINT    NOT NULL,
    year            SMALLINT    NOT NULL,
    is_weekend      BOOLEAN     NOT NULL DEFAULT FALSE
    -- Redshift: SORTKEY (full_date)
);

-- ─── Dimension: Customers (SCD Type 2) ──────────────────────────────────────
CREATE TABLE IF NOT EXISTS dim_customers (
    customer_key               SERIAL      PRIMARY KEY,
    customer_id                VARCHAR(50) NOT NULL,
    customer_unique_id         VARCHAR(50),
    customer_zip_code_prefix   VARCHAR(10),
    customer_city              VARCHAR(100),
    customer_state             VARCHAR(5),
    -- SCD Type 2 columns
    valid_from                 TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    valid_to                   TIMESTAMP   DEFAULT '9999-12-31 23:59:59',
    is_current                 BOOLEAN     NOT NULL DEFAULT TRUE
    -- Redshift: DISTKEY (customer_id)
);

CREATE INDEX IF NOT EXISTS idx_dim_customers_id ON dim_customers(customer_id);
CREATE INDEX IF NOT EXISTS idx_dim_customers_current ON dim_customers(is_current);

-- ─── Dimension: Products ────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS dim_products (
    product_key                SERIAL      PRIMARY KEY,
    product_id                 VARCHAR(50) NOT NULL UNIQUE,
    product_category_name      VARCHAR(100),
    product_name_length        INTEGER,
    product_description_length INTEGER,
    product_photos_qty         INTEGER,
    product_weight_g           NUMERIC(10, 2),
    product_length_cm          NUMERIC(10, 2),
    product_height_cm          NUMERIC(10, 2),
    product_width_cm           NUMERIC(10, 2)
    -- Redshift: DISTKEY (product_id)
);

-- ─── Dimension: Sellers ─────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS dim_sellers (
    seller_key                 SERIAL      PRIMARY KEY,
    seller_id                  VARCHAR(50) NOT NULL UNIQUE,
    seller_zip_code_prefix     VARCHAR(10),
    seller_city                VARCHAR(100),
    seller_state               VARCHAR(5)
    -- Redshift: DISTKEY (seller_id)
);

-- ─── Fact: Orders ───────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS fact_orders (
    order_id                   VARCHAR(50) NOT NULL,
    order_item_id              INTEGER     NOT NULL DEFAULT 1,
    customer_key               INTEGER,     -- FK: dim_customers(customer_key) [informational]
    product_key                INTEGER,     -- FK: dim_products(product_key) [informational]
    seller_key                 INTEGER,     -- FK: dim_sellers(seller_key) [informational]
    date_key                   INTEGER,     -- FK: dim_date(date_key) [informational]
    order_status               VARCHAR(20),
    price                      NUMERIC(10, 2),
    freight_value              NUMERIC(10, 2),
    order_purchase_timestamp   TIMESTAMP,
    order_approved_at          TIMESTAMP,
    order_delivered_carrier_date   TIMESTAMP,
    order_delivered_customer_date  TIMESTAMP,
    order_estimated_delivery_date  TIMESTAMP,
    PRIMARY KEY (order_id, order_item_id)
    -- Redshift: DISTKEY (order_id), SORTKEY (order_purchase_timestamp)
);

CREATE INDEX IF NOT EXISTS idx_fact_orders_date ON fact_orders(date_key);
CREATE INDEX IF NOT EXISTS idx_fact_orders_customer ON fact_orders(customer_key);

-- ─── Populate dim_date (2016–2020) ──────────────────────────────────────────
INSERT INTO dim_date (date_key, full_date, day_of_month, day_of_week, day_name,
                      week_of_year, month_num, month_name, quarter, year, is_weekend)
SELECT
    TO_CHAR(d, 'YYYYMMDD')::INTEGER AS date_key,
    d AS full_date,
    EXTRACT(DAY FROM d)::SMALLINT AS day_of_month,
    EXTRACT(ISODOW FROM d)::SMALLINT AS day_of_week,
    TO_CHAR(d, 'Day') AS day_name,
    EXTRACT(WEEK FROM d)::SMALLINT AS week_of_year,
    EXTRACT(MONTH FROM d)::SMALLINT AS month_num,
    TO_CHAR(d, 'Month') AS month_name,
    EXTRACT(QUARTER FROM d)::SMALLINT AS quarter,
    EXTRACT(YEAR FROM d)::SMALLINT AS year,
    EXTRACT(ISODOW FROM d) IN (6, 7) AS is_weekend
FROM GENERATE_SERIES('2016-01-01'::DATE, '2030-12-31'::DATE, '1 day'::INTERVAL) AS d
ON CONFLICT (date_key) DO NOTHING;
