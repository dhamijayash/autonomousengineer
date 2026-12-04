-- Migrated from Redshift integration_claims.claim_transaction (view integration_claims.v_claim_transaction; load: delete_insert)
{{ config(
    materialized='incremental',
    incremental_strategy='insert_overwrite',
    partition_by=['txn_date']
) }}

SELECT
    claim_txn_id,
    claim_no,
    txn_type,
    txn_date,
    accounting_period,
    paid_amt,
    reserve_movement_amt,
    recovery_amt,
    currency_cd,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
SELECT
  t.claim_txn_id,
  t.claim_no,
  CASE
    WHEN t.txn_type = 'PAY'
    THEN 'PAYMENT'
    WHEN t.txn_type = 'RES'
    THEN 'RESERVE_CHANGE'
    WHEN t.txn_type = 'REC'
    THEN 'RECOVERY'
    ELSE 'OTHER'
  END AS txn_type,
  t.txn_dt AS txn_date,
  DATE_FORMAT(t.txn_dt, 'yyyyMM') AS accounting_period,
  CASE WHEN t.txn_type = 'PAY' THEN t.amount ELSE 0 END AS paid_amt,
  CASE WHEN t.txn_type = 'RES' THEN t.amount ELSE 0 END AS reserve_movement_amt,
  CASE WHEN t.txn_type = 'REC' THEN ABS(t.amount) ELSE 0 END AS recovery_amt,
  COALESCE(t.currency_cd, 'AUD') AS currency_cd
FROM (
  SELECT
    rt.*,
    ROW_NUMBER() OVER (PARTITION BY rt.claim_txn_id ORDER BY rt._load_ts DESC NULLS FIRST) AS rn
  FROM {{ source('ingestion_claims', 'raw_claim_transaction') }} AS rt
) AS t
WHERE
  t.rn = 1
) AS src
