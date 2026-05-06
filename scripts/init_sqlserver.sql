-- =============================================================================
-- Olist Data Engineering Project — SQL Server Initialization
-- Creates the olist database and loads customers/sellers from mounted CSVs
-- =============================================================================

-- Create database
IF NOT EXISTS (SELECT name FROM sys.databases WHERE name = 'olist')
BEGIN
    CREATE DATABASE olist;
END
GO

USE olist;
GO

-- ─── Customers Table ────────────────────────────────────────────────────────
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'customers')
BEGIN
    CREATE TABLE customers (
        customer_id                VARCHAR(50)  PRIMARY KEY,
        customer_unique_id         VARCHAR(50)  NOT NULL,
        customer_zip_code_prefix   VARCHAR(10),
        customer_city              VARCHAR(100),
        customer_state             VARCHAR(5)
    );
END
GO

-- ─── Sellers Table ──────────────────────────────────────────────────────────
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'sellers')
BEGIN
    CREATE TABLE sellers (
        seller_id                  VARCHAR(50)  PRIMARY KEY,
        seller_zip_code_prefix     VARCHAR(10),
        seller_city                VARCHAR(100),
        seller_state               VARCHAR(5)
    );
END
GO

-- ─── Load Customers from CSV ────────────────────────────────────────────────
-- CSV files are mounted at /data from the host ./data directory
IF NOT EXISTS (SELECT TOP 1 1 FROM customers)
BEGIN
    BULK INSERT customers
    FROM '/data/olist_customers_dataset.csv'
    WITH (
        FIRSTROW = 2,
        FIELDTERMINATOR = ',',
        ROWTERMINATOR = '\n',
        TABLOCK,
        ERRORFILE = '/tmp/customers_errors.log',
        MAXERRORS = 100
    );
    PRINT 'Customers loaded successfully.';
END
ELSE
BEGIN
    PRINT 'Customers table already populated, skipping.';
END
GO

-- ─── Load Sellers from CSV ──────────────────────────────────────────────────
IF NOT EXISTS (SELECT TOP 1 1 FROM sellers)
BEGIN
    BULK INSERT sellers
    FROM '/data/olist_sellers_dataset.csv'
    WITH (
        FIRSTROW = 2,
        FIELDTERMINATOR = ',',
        ROWTERMINATOR = '\n',
        TABLOCK,
        ERRORFILE = '/tmp/sellers_errors.log',
        MAXERRORS = 100
    );
    PRINT 'Sellers loaded successfully.';
END
ELSE
BEGIN
    PRINT 'Sellers table already populated, skipping.';
END
GO

-- ─── Verification ───────────────────────────────────────────────────────────
SELECT 'customers' AS table_name, COUNT(*) AS row_count FROM customers
UNION ALL
SELECT 'sellers'   AS table_name, COUNT(*) AS row_count FROM sellers;
GO
