-- Migrated from Redshift integration_corporate.dim_org_unit (view integration_corporate.v_dim_org_unit; load: full_refresh)
{{ config(
    materialized='table'
) }}

SELECT
    org_unit_id,
    org_unit_name,
    parent_org_unit_id,
    division,
    org_level,
    org_path,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
WITH RECURSIVE src(org_unit_id, org_unit_name, parent_org_unit_id, division) AS (
  SELECT
    x.org_unit_id,
    x.org_unit_name,
    NULLIF(TRIM(x.parent_org_unit_id), ''),
    x.division
  FROM (
    SELECT
      o.*,
      ROW_NUMBER() OVER (PARTITION BY o.org_unit_id ORDER BY o._load_ts DESC NULLS FIRST) AS rn
    FROM {{ source('ingestion_corporate', 'raw_org_unit') }} AS o
  ) AS x
  WHERE
    x.rn = 1
), tree(org_unit_id, org_level, org_path) AS (
  SELECT
    s.org_unit_id,
    1,
    CAST(s.org_unit_name AS STRING)
  FROM src AS s
  WHERE
    s.parent_org_unit_id IS NULL
  UNION ALL
  SELECT
    s.org_unit_id,
    t.org_level + 1,
    CAST(t.org_path || ' / ' || s.org_unit_name AS STRING)
  FROM src AS s
  JOIN tree AS t
    ON s.parent_org_unit_id = t.org_unit_id
  WHERE
    t.org_level < 12
)
SELECT
  s.org_unit_id,
  TRIM(s.org_unit_name) AS org_unit_name,
  s.parent_org_unit_id,
  COALESCE(s.division, 'Unassigned') AS division,
  t.org_level,
  t.org_path
FROM src AS s
LEFT JOIN tree AS t
  ON t.org_unit_id = s.org_unit_id
) AS src
