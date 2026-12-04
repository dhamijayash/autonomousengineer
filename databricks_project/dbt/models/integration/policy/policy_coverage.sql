-- Migrated from Redshift integration_policy.policy_coverage (view integration_policy.v_policy_coverage; load: full_refresh)
{{ config(
    materialized='table',
    liquid_clustered_by=['policy_no']
) }}

SELECT
    policy_no,
    coverage_cd,
    coverage_desc,
    limit_amt,
    deductible_amt,
    annual_premium,
    effective_date,
    expiry_date,
    coverage_days,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
SELECT
  c.policy_no,
  UPPER(TRIM(c.coverage_cd)) AS coverage_cd,
  TRIM(c.coverage_desc) AS coverage_desc,
  COALESCE(c.limit_amt, 0) AS limit_amt,
  COALESCE(c.deductible_amt, 0) AS deductible_amt,
  ROUND(c.premium_amt * 365.0 / NULLIF(DATEDIFF(c.expiry_dt, c.effective_dt), 0), 2) AS annual_premium,
  c.effective_dt AS effective_date,
  c.expiry_dt AS expiry_date,
  DATEDIFF(c.expiry_dt, c.effective_dt) AS coverage_days
FROM (
  SELECT
    rc.*,
    ROW_NUMBER() OVER (PARTITION BY rc.policy_no, rc.coverage_cd ORDER BY rc._load_ts DESC NULLS FIRST) AS rn
  FROM {{ source('ingestion_policy', 'raw_policy_coverage') }} AS rc
) AS c
WHERE
  c.rn = 1
) AS src
