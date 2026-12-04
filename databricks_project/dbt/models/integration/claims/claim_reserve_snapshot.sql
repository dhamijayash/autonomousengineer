-- Migrated from Redshift integration_claims.claim_reserve_snapshot (view integration_claims.v_claim_reserve_snapshot; load: delete_insert)
{{ config(
    materialized='incremental',
    incremental_strategy='insert_overwrite',
    partition_by=['valuation_date']
) }}

SELECT
    claim_no,
    valuation_date,
    indemnity_reserve,
    expense_reserve,
    total_reserve,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
SELECT
  r.claim_no,
  r.valuation_dt AS valuation_date,
  SUM(CASE WHEN r.reserve_type = 'INDEM' THEN r.reserve_amt ELSE 0 END) AS indemnity_reserve,
  SUM(CASE WHEN r.reserve_type = 'EXP' THEN r.reserve_amt ELSE 0 END) AS expense_reserve,
  SUM(r.reserve_amt) AS total_reserve
FROM (
  SELECT DISTINCT
    claim_no,
    reserve_type,
    reserve_amt,
    valuation_dt
  FROM {{ source('ingestion_claims', 'raw_claim_reserve') }}
) AS r
GROUP BY
  r.claim_no,
  r.valuation_dt
) AS src
