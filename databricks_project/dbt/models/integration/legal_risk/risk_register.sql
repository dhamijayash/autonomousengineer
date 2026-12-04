-- Migrated from Redshift integration_legal_risk.risk_register (view integration_legal_risk.v_risk_register; load: full_refresh)
{{ config(
    materialized='table'
) }}

SELECT
    risk_id,
    risk_title,
    risk_category,
    org_unit_id,
    division,
    inherent_score,
    residual_score,
    risk_rating,
    control_effectiveness,
    owner_employee_id,
    owner_name,
    review_date,
    is_overdue_review,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
SELECT
  r.risk_id,
  TRIM(r.risk_title) AS risk_title,
  UPPER(r.risk_category) AS risk_category,
  r.org_unit_id,
  COALESCE(ou.division, 'Unassigned') AS division,
  CAST((
    r.inherent_likelihood * r.inherent_impact
  ) AS SMALLINT) AS inherent_score,
  CAST((
    r.residual_likelihood * r.residual_impact
  ) AS SMALLINT) AS residual_score,
  CASE
    WHEN r.residual_likelihood * r.residual_impact >= 20
    THEN 'EXTREME'
    WHEN r.residual_likelihood * r.residual_impact >= 12
    THEN 'HIGH'
    WHEN r.residual_likelihood * r.residual_impact >= 6
    THEN 'MEDIUM'
    ELSE 'LOW'
  END AS risk_rating,
  UPPER(r.control_effectiveness) AS control_effectiveness,
  r.owner_employee_id,
  emp.full_name AS owner_name,
  r.review_dt AS review_date,
  (
    r.review_dt < DATE_ADD(MONTH, -12, CAST(CURRENT_TIMESTAMP() AS DATE))
  ) AS is_overdue_review
FROM (
  SELECT
    rr.*,
    ROW_NUMBER() OVER (PARTITION BY rr.risk_id ORDER BY rr._load_ts DESC NULLS FIRST) AS rn
  FROM {{ source('ingestion_legal_risk', 'raw_risk_register') }} AS rr
) AS r
LEFT JOIN {{ ref('dim_org_unit') }} AS ou
  ON ou.org_unit_id = r.org_unit_id
LEFT JOIN {{ ref('dim_employee') }} AS emp
  ON emp.employee_id = r.owner_employee_id
WHERE
  r.rn = 1
) AS src
