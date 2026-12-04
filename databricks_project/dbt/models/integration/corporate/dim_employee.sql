-- Migrated from Redshift integration_corporate.dim_employee (view integration_corporate.v_dim_employee; load: full_refresh)
{{ config(
    materialized='table',
    liquid_clustered_by=['employee_id']
) }}

SELECT
    employee_id,
    full_name,
    email,
    org_unit_id,
    cost_centre_cd,
    job_title,
    grade,
    hire_date,
    termination_date,
    is_active,
    tenure_years,
    manager_id,
    salary_band,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
SELECT
  e.employee_id,
  INITCAP(TRIM(e.first_name) || ' ' || TRIM(e.last_name)) AS full_name,
  LOWER(TRIM(e.email)) AS email,
  e.org_unit_id,
  e.cost_centre_cd,
  TRIM(e.job_title) AS job_title,
  UPPER(e.grade) AS grade,
  e.hire_dt AS hire_date,
  e.termination_dt AS termination_date,
  (
    e.termination_dt IS NULL OR e.termination_dt > CAST(CURRENT_TIMESTAMP() AS DATE)
  ) AS is_active,
  ROUND(
    DATEDIFF(COALESCE(e.termination_dt, CAST(CURRENT_TIMESTAMP() AS DATE)), e.hire_dt) / 365.25,
    2
  ) AS tenure_years,
  e.manager_id,
  CASE
    WHEN e.annual_salary < 80000
    THEN 'B1'
    WHEN e.annual_salary < 120000
    THEN 'B2'
    WHEN e.annual_salary < 180000
    THEN 'B3'
    WHEN e.annual_salary < 250000
    THEN 'B4'
    ELSE 'B5'
  END AS salary_band
FROM (
  SELECT
    re.*,
    ROW_NUMBER() OVER (PARTITION BY re.employee_id ORDER BY re._load_ts DESC NULLS FIRST) AS rn
  FROM {{ source('ingestion_corporate', 'raw_employee') }} AS re
) AS e
WHERE
  e.rn = 1 AND COALESCE(e.employment_type, 'PERM') <> 'CONTRACTOR'
) AS src
