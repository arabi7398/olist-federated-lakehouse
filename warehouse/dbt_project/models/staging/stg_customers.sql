-- models/staging/stg_customers.sql
-- Deduplicate and normalize customer data

WITH source AS (
    SELECT * FROM {{ source('raw', 'dim_customers') }}
),

deduplicated AS (
    SELECT
        customer_key,
        customer_id,
        customer_unique_id,
        TRIM(customer_zip_code_prefix)                AS customer_zip_code_prefix,
        INITCAP(TRIM(customer_city))                  AS customer_city,
        UPPER(TRIM(customer_state))                   AS customer_state,
        valid_from,
        valid_to,
        is_current,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id, is_current
            ORDER BY valid_from DESC
        ) AS row_num
    FROM source
)

SELECT
    customer_key,
    customer_id,
    customer_unique_id,
    customer_zip_code_prefix,
    customer_city,
    customer_state,
    valid_from,
    valid_to,
    is_current
FROM deduplicated
WHERE row_num = 1
