-- models/staging/stg_orders.sql
-- Clean and cast raw fact_orders from the streaming pipeline

WITH source AS (
    SELECT * FROM {{ source('raw', 'fact_orders') }}
)

SELECT
    order_id,
    order_item_id,
    customer_key,
    product_key,
    seller_key,
    date_key,
    LOWER(TRIM(order_status))                    AS order_status,
    COALESCE(price, 0)::NUMERIC(10, 2)           AS price,
    COALESCE(freight_value, 0)::NUMERIC(10, 2)   AS freight_value,
    order_purchase_timestamp,
    order_approved_at,
    order_delivered_carrier_date,
    order_delivered_customer_date,
    order_estimated_delivery_date
FROM source
WHERE order_id IS NOT NULL
