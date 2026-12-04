-- Migrated from Redshift integration_policy.dim_policy (view integration_policy.v_dim_policy, procedure integration_policy.sp_load_dim_policy; load: procedure)
{{ config(
    materialized='view'
) }}

SELECT
    policy_no,
    product_cd,
    product_line,
    party_id,
    broker_id,
    inception_date,
    expiry_date,
    policy_status,
    sum_insured,
    currency_cd,
    channel,
    state_cd,
    policy_term_months,
    endorsement_count,
    row_hash,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    dbt_updated_at AS _load_ts,
    XXHASH64(dbt_scd_id) AS policy_sk,
    dbt_valid_from AS effective_from,
    COALESCE(dbt_valid_to, TIMESTAMP'9999-12-31 00:00:00') AS effective_to,
    dbt_valid_to IS NULL AS is_current
FROM {{ ref('snap_dim_policy') }}
