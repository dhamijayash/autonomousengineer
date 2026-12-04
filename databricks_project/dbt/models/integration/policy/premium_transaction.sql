-- Migrated from Redshift integration_policy.premium_transaction (view integration_policy.v_premium_transaction, procedure integration_policy.sp_merge_premium_transaction; load: procedure)
{{ config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='txn_id',
    liquid_clustered_by=['txn_date', 'policy_no']
) }}

SELECT
    txn_id,
    policy_no,
    txn_type,
    txn_date,
    effective_date,
    accounting_period,
    gross_written_premium,
    tax_amt,
    commission_amt,
    net_premium,
    currency_cd,
    source_updated_ts,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
SELECT
  t.txn_id,
  t.policy_no,
  CASE
    WHEN t.txn_type = 'NB'
    THEN 'NEW_BUSINESS'
    WHEN t.txn_type = 'REN'
    THEN 'RENEWAL'
    WHEN t.txn_type = 'END'
    THEN 'ENDORSEMENT'
    WHEN t.txn_type = 'CAN'
    THEN 'CANCELLATION'
    WHEN t.txn_type = 'REI'
    THEN 'REINSTATEMENT'
    ELSE 'OTHER'
  END AS txn_type,
  t.txn_dt AS txn_date,
  t.effective_dt AS effective_date,
  DATE_FORMAT(t.txn_dt, 'yyyyMM') AS accounting_period,
  CASE WHEN t.txn_type = 'CAN' THEN -ABS(t.gross_premium) ELSE t.gross_premium END AS gross_written_premium,
  COALESCE(t.tax_amt, 0) AS tax_amt,
  COALESCE(t.commission_amt, 0) AS commission_amt,
  CASE WHEN t.txn_type = 'CAN' THEN -ABS(t.gross_premium) ELSE t.gross_premium END - COALESCE(t.commission_amt, 0) AS net_premium,
  COALESCE(t.currency_cd, 'AUD') AS currency_cd,
  t.updated_ts AS source_updated_ts
FROM (
  SELECT
    rt.*,
    ROW_NUMBER() OVER (
      PARTITION BY rt.txn_id
      ORDER BY rt.updated_ts DESC NULLS FIRST, rt._load_ts DESC NULLS FIRST
    ) AS rn
  FROM {{ source('ingestion_policy', 'raw_premium_transaction') }} AS rt
) AS t
WHERE
  t.rn = 1
) AS src
{% if is_incremental() %}
WHERE src.source_updated_ts > (SELECT COALESCE(MAX(source_updated_ts), TIMESTAMP'1900-01-01') FROM {{ this }})
{% endif %}
