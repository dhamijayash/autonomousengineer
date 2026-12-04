CREATE OR REPLACE VIEW integration_corporate.v_dim_employee AS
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
    (e.termination_dt IS NULL OR e.termination_dt > TRUNC(GETDATE())) AS is_active,
    ROUND(DATEDIFF(day, e.hire_dt, NVL(e.termination_dt, TRUNC(GETDATE()))) / 365.25, 2) AS tenure_years,
    e.manager_id,
    CASE
        WHEN e.annual_salary < 80000 THEN 'B1'
        WHEN e.annual_salary < 120000 THEN 'B2'
        WHEN e.annual_salary < 180000 THEN 'B3'
        WHEN e.annual_salary < 250000 THEN 'B4'
        ELSE 'B5'
    END AS salary_band
FROM (
    SELECT re.*,
           ROW_NUMBER() OVER (PARTITION BY re.employee_id ORDER BY re._load_ts DESC) AS rn
    FROM ingestion_corporate.raw_employee re
) e
WHERE e.rn = 1
  AND NVL(e.employment_type, 'PERM') <> 'CONTRACTOR';
