-- models/marts/fct_daily_sales.sql
-- Incremental model aggregating daily revenue and order counts by state

{{
    config(
        materialized='incremental',
        unique_key=['date_key', 'customer_state'],
        incremental_strategy='merge'
    )
}}

WITH orders AS (
    SELECT * FROM {{ ref('stg_orders') }}
),

customers AS (
    SELECT * FROM {{ ref('stg_customers') }}
    WHERE is_current = TRUE
),

enriched AS (
    SELECT
        o.date_key,
        c.customer_state,
        o.price,
        o.freight_value,
        o.order_id,
        o.order_status
    FROM orders o
    LEFT JOIN customers c ON o.customer_key = c.customer_key
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    {% if is_incremental() %}
        AND o.date_key > (SELECT COALESCE(MAX(date_key), 0) FROM {{ this }})
    {% endif %}
)

SELECT
    date_key,
    COALESCE(customer_state, 'UNKNOWN')      AS customer_state,
    COUNT(DISTINCT order_id)                  AS order_count,
    SUM(price)::NUMERIC(12, 2)               AS total_revenue,
    SUM(freight_value)::NUMERIC(12, 2)       AS total_freight,
    SUM(price + freight_value)::NUMERIC(12, 2)  AS total_gmv,
    AVG(price)::NUMERIC(10, 2)               AS avg_order_value,
    COUNT(*)                                  AS item_count
FROM enriched
GROUP BY date_key, COALESCE(customer_state, 'UNKNOWN')
