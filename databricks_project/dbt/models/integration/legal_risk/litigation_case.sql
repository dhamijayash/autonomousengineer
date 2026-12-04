-- Migrated from Redshift integration_legal_risk.litigation_case (view integration_legal_risk.v_litigation_case; load: full_refresh)
{{ config(
    materialized='table',
    liquid_clustered_by=['filed_date', 'claim_no']
) }}

SELECT
    case_id,
    claim_no,
    case_type,
    filed_date,
    case_status,
    is_open,
    estimated_exposure,
    settled_amt,
    days_open,
    defence_firm,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
SELECT
  l.case_id,
  l.claim_no,
  UPPER(l.case_type) AS case_type,
  l.filed_dt AS filed_date,
  UPPER(l.case_status) AS case_status,
  (
    NOT UPPER(l.case_status) IN ('SETTLED', 'DISMISSED', 'CLOSED')
  ) AS is_open,
  COALESCE(l.estimated_exposure, 0) AS estimated_exposure,
  COALESCE(l.settled_amt, 0) AS settled_amt,
  DATEDIFF(COALESCE(l.closed_dt, CAST(CURRENT_TIMESTAMP() AS DATE)), l.filed_dt) AS days_open,
  TRIM(l.defence_firm) AS defence_firm
FROM (
  SELECT
    rl.*,
    ROW_NUMBER() OVER (PARTITION BY rl.case_id ORDER BY rl._load_ts DESC NULLS FIRST) AS rn
  FROM {{ source('ingestion_legal_risk', 'raw_litigation_case') }} AS rl
) AS l
WHERE
  l.rn = 1
) AS src
