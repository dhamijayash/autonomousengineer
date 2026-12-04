-- Migrated from Redshift integration_claims.claim (view integration_claims.v_claim, procedure integration_claims.sp_merge_claim; load: procedure)
{{ config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='claim_no',
    liquid_clustered_by=['loss_date', 'claim_no']
) }}

SELECT
    claim_no,
    policy_no,
    loss_date,
    reported_date,
    report_lag_days,
    claim_status,
    loss_cause,
    loss_state_cd,
    claimant_party_id,
    adjuster_id,
    catastrophe_cd,
    catastrophe_name,
    is_catastrophe,
    total_paid,
    total_reserve,
    total_recovery,
    total_incurred,
    is_open,
    source_updated_ts,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
WITH hdr AS (
  SELECT
    h.*,
    ROW_NUMBER() OVER (
      PARTITION BY h.claim_no
      ORDER BY h.updated_ts DESC NULLS FIRST, h._load_ts DESC NULLS FIRST
    ) AS rn
  FROM {{ source('ingestion_claims', 'raw_claim_header') }} AS h
), txn AS (
  SELECT
    t.claim_no,
    SUM(CASE WHEN t.txn_type = 'PAY' THEN t.amount ELSE 0 END) AS total_paid,
    SUM(CASE WHEN t.txn_type = 'REC' THEN ABS(t.amount) ELSE 0 END) AS total_recovery
  FROM (
    SELECT DISTINCT
      claim_txn_id,
      claim_no,
      txn_type,
      amount
    FROM {{ source('ingestion_claims', 'raw_claim_transaction') }}
  ) AS t
  GROUP BY
    t.claim_no
), rsv AS (
  SELECT
    r.claim_no,
    SUM(r.reserve_amt) AS total_reserve
  FROM (
    SELECT
      rr.claim_no,
      rr.reserve_amt,
      ROW_NUMBER() OVER (
        PARTITION BY rr.claim_no, rr.reserve_type
        ORDER BY rr.valuation_dt DESC NULLS FIRST, rr._load_ts DESC NULLS FIRST
      ) AS rn
    FROM {{ source('ingestion_claims', 'raw_claim_reserve') }} AS rr
  ) AS r
  WHERE
    r.rn = 1
  GROUP BY
    r.claim_no
), cat AS (
  SELECT DISTINCT
    cat_cd,
    cat_name,
    event_start_dt,
    event_end_dt
  FROM {{ source('ingestion_claims', 'raw_catastrophe_event') }}
)
SELECT
  h.claim_no,
  h.policy_no,
  h.loss_dt AS loss_date,
  h.reported_dt AS reported_date,
  DATEDIFF(h.reported_dt, h.loss_dt) AS report_lag_days,
  CASE
    WHEN h.claim_status = 'O'
    THEN 'OPEN'
    WHEN h.claim_status = 'RO'
    THEN 'REOPENED'
    WHEN h.claim_status = 'C'
    THEN 'CLOSED'
    WHEN h.claim_status = 'W'
    THEN 'WITHDRAWN'
    WHEN h.claim_status = 'D'
    THEN 'DECLINED'
    ELSE 'UNKNOWN'
  END AS claim_status,
  CASE h.loss_cause_cd
    WHEN 'COL'
    THEN 'Collision'
    WHEN 'THF'
    THEN 'Theft'
    WHEN 'FIR'
    THEN 'Fire'
    WHEN 'STM'
    THEN 'Storm'
    WHEN 'FLD'
    THEN 'Flood'
    WHEN 'WTR'
    THEN 'Water Damage'
    WHEN 'LIA'
    THEN 'Liability'
    WHEN 'INJ'
    THEN 'Injury'
    ELSE 'Other'
  END AS loss_cause,
  UPPER(h.loss_state_cd) AS loss_state_cd,
  h.claimant_party_id,
  h.adjuster_id,
  NULLIF(TRIM(h.catastrophe_cd), '') AS catastrophe_cd,
  cat.cat_name AS catastrophe_name,
  (
    NOT cat.cat_cd IS NULL
  ) AS is_catastrophe,
  COALESCE(txn.total_paid, 0) AS total_paid,
  COALESCE(rsv.total_reserve, 0) AS total_reserve,
  COALESCE(txn.total_recovery, 0) AS total_recovery,
  COALESCE(txn.total_paid, 0) + COALESCE(rsv.total_reserve, 0) - COALESCE(txn.total_recovery, 0) AS total_incurred,
  (
    h.claim_status IN ('O', 'RO')
  ) AS is_open,
  h.updated_ts AS source_updated_ts
FROM hdr AS h
LEFT JOIN txn
  ON txn.claim_no = h.claim_no
LEFT JOIN rsv
  ON rsv.claim_no = h.claim_no
LEFT JOIN cat
  ON cat.cat_cd = NULLIF(TRIM(h.catastrophe_cd), '')
  AND h.loss_dt BETWEEN cat.event_start_dt AND COALESCE(cat.event_end_dt, h.loss_dt)
WHERE
  h.rn = 1
) AS src
