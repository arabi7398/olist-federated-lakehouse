-- ClickHouse Real-Time Streaming Setup
-- This script configures the Kafka Engine and Materialized Views for real-time KPI reporting.

-- 1. Kafka Queue Table
CREATE TABLE IF NOT EXISTS olist_orders_queue (
    order_id String,
    customer_id String,
    order_status String,
    order_purchase_timestamp String,
    order_delivered_customer_date String,
    order_estimated_delivery_date String
) ENGINE = Kafka
SETTINGS kafka_broker_list = 'kafka:29092',
         kafka_topic_list = 'olist.orders',
         kafka_group_name = 'clickhouse_group',
         kafka_format = 'JSONEachRow',
         kafka_skip_broken_messages = 1;

-- 2. Destination Table (Optimized for Analytics)
CREATE TABLE IF NOT EXISTS olist_orders (
    order_id String,
    customer_id String,
    order_status String,
    order_purchase_timestamp DateTime,
    order_delivered_customer_date Nullable(DateTime),
    order_estimated_delivery_date DateTime,
    processed_at DateTime DEFAULT now()
) ENGINE = MergeTree()
ORDER BY order_purchase_timestamp;

-- 3. Materialized View (The "Real-Time Bridge")
CREATE MATERIALIZED VIEW IF NOT EXISTS olist_orders_mv TO olist_orders AS
SELECT 
    order_id,
    customer_id,
    order_status,
    parseDateTimeBestEffort(order_purchase_timestamp) as order_purchase_timestamp,
    if(order_delivered_customer_date = '', null, parseDateTimeBestEffort(order_delivered_customer_date)) as order_delivered_customer_date,
    parseDateTimeBestEffort(order_estimated_delivery_date) as order_estimated_delivery_date,
    now() as processed_at
FROM olist_orders_queue;

-- 4. Sample KPI View (Live Daily Sales)
CREATE VIEW IF NOT EXISTS live_daily_orders AS
SELECT 
    toStartOfDay(order_purchase_timestamp) as day,
    count() as order_count,
    uniq(customer_id) as unique_customers
FROM olist_orders
GROUP BY day
ORDER BY day DESC;
