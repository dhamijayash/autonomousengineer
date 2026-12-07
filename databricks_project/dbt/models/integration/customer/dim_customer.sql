-- Migrated from Redshift integration_customer.dim_customer (view integration_customer.v_dim_customer, procedure integration_customer.sp_load_dim_customer; load: procedure)
{{ config(
    materialized='view'
) }}

SELECT
    party_id,
    party_type,
    full_name,
    date_of_birth,
    age_band,
    gender,
    email,
    phone,
    primary_state_cd,
    primary_postcode,
    marketing_consent,
    customer_status,
    row_hash,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    dbt_updated_at AS _load_ts,
    XXHASH64(dbt_scd_id) AS customer_sk,
    dbt_valid_from AS effective_from,
    COALESCE(dbt_valid_to, TIMESTAMP'9999-12-31 00:00:00') AS effective_to,
    dbt_valid_to IS NULL AS is_current
FROM {{ ref('snap_dim_customer') }}
