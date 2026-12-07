-- Migrated from Redshift insights_corporate.headcount_by_unit (view insights_corporate.v_headcount_by_unit; load: delete_insert)
{{ config(
    materialized='incremental',
    incremental_strategy='insert_overwrite',
    partition_by=['snapshot_date']
) }}

SELECT
    snapshot_date,
    division,
    org_unit_name,
    active_headcount,
    new_hires_ytd,
    leavers_ytd,
    attrition_rate_pct,
    avg_tenure_years,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
WITH params AS (
  SELECT
    CAST(CURRENT_TIMESTAMP() AS DATE) AS snapshot_date,
    {{ f_fiscal_year_start('CAST(CURRENT_TIMESTAMP() AS DATE)') }} AS fy_start
), agg AS (
  SELECT
    p.snapshot_date,
    ou.division,
    ou.org_unit_name,
    SUM(CASE WHEN e.is_active THEN 1 ELSE 0 END) AS active_headcount,
    SUM(CASE WHEN e.hire_date >= p.fy_start THEN 1 ELSE 0 END) AS new_hires_ytd,
    SUM(
      CASE
        WHEN e.termination_date BETWEEN p.fy_start AND p.snapshot_date
        THEN 1
        ELSE 0
      END
    ) AS leavers_ytd,
    ROUND(AVG(CASE WHEN e.is_active THEN e.tenure_years END), 2) AS avg_tenure_years
  FROM {{ ref('dim_employee') }} AS e
  JOIN {{ ref('dim_org_unit') }} AS ou
    ON ou.org_unit_id = e.org_unit_id
  CROSS JOIN params AS p
  GROUP BY
    p.snapshot_date,
    ou.division,
    ou.org_unit_name
)
SELECT
  snapshot_date,
  division,
  org_unit_name,
  active_headcount,
  new_hires_ytd,
  leavers_ytd,
  ROUND(CAST(leavers_ytd AS DECIMAL(18, 4)) / NULLIF(active_headcount, 0) * 100, 4) AS attrition_rate_pct,
  avg_tenure_years
FROM agg
) AS src
