-- Migrated from Redshift integration_corporate.dim_cost_centre (view integration_corporate.v_dim_cost_centre; load: full_refresh)
{{ config(
    materialized='table'
) }}

SELECT
    cost_centre_cd,
    cost_centre_name,
    org_unit_id,
    division,
    annual_budget,
    monthly_budget,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
WITH cc AS (
  SELECT
    c.*,
    ROW_NUMBER() OVER (PARTITION BY c.cost_centre_cd ORDER BY c._load_ts DESC NULLS FIRST) AS rn
  FROM {{ source('ingestion_corporate', 'raw_cost_centre') }} AS c
), ou AS (
  SELECT DISTINCT
    org_unit_id,
    division
  FROM {{ source('ingestion_corporate', 'raw_org_unit') }}
)
SELECT
  cc.cost_centre_cd,
  TRIM(cc.cost_centre_name) AS cost_centre_name,
  cc.org_unit_id,
  COALESCE(ou.division, 'Unassigned') AS division,
  COALESCE(cc.annual_budget, 0) AS annual_budget,
  ROUND(COALESCE(cc.annual_budget, 0) / 12, 2) AS monthly_budget
FROM cc
LEFT JOIN ou
  ON ou.org_unit_id = cc.org_unit_id
WHERE
  cc.rn = 1
) AS src
