-- Migrated from Redshift integration_legal_risk.regulatory_breach (view integration_legal_risk.v_regulatory_breach; load: full_refresh)
{{ config(
    materialized='table'
) }}

SELECT
    breach_id,
    regulator,
    breach_type,
    identified_date,
    reported_date,
    days_to_report,
    is_late_report,
    severity,
    breach_status,
    is_open,
    remediation_cost,
    division,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
SELECT
  b.breach_id,
  UPPER(b.regulator) AS regulator,
  b.breach_type,
  b.identified_dt AS identified_date,
  b.reported_dt AS reported_date,
  DATEDIFF(COALESCE(b.reported_dt, CAST(CURRENT_TIMESTAMP() AS DATE)), b.identified_dt) AS days_to_report,
  (
    DATEDIFF(COALESCE(b.reported_dt, CAST(CURRENT_TIMESTAMP() AS DATE)), b.identified_dt) > CASE
      WHEN UPPER(b.regulator) = 'APRA'
      THEN 10
      WHEN UPPER(b.regulator) = 'ASIC'
      THEN 30
      WHEN UPPER(b.regulator) = 'OAIC'
      THEN 30
      ELSE 30
    END
  ) AS is_late_report,
  UPPER(b.severity) AS severity,
  UPPER(b.breach_status) AS breach_status,
  (
    NOT UPPER(b.breach_status) IN ('CLOSED', 'REMEDIATED')
  ) AS is_open,
  COALESCE(b.remediation_cost, 0) AS remediation_cost,
  COALESCE(ou.division, 'Unassigned') AS division
FROM (
  SELECT
    rb.*,
    ROW_NUMBER() OVER (PARTITION BY rb.breach_id ORDER BY rb._load_ts DESC NULLS FIRST) AS rn
  FROM {{ source('ingestion_legal_risk', 'raw_regulatory_breach') }} AS rb
) AS b
LEFT JOIN {{ ref('dim_org_unit') }} AS ou
  ON ou.org_unit_id = b.org_unit_id
WHERE
  b.rn = 1
) AS src
