CREATE OR REPLACE TABLE ins_dwh.ingestion_corporate.raw_employee (
    employee_id STRING,
    first_name STRING,
    last_name STRING,
    email STRING,
    org_unit_id STRING,
    cost_centre_cd STRING,
    job_title STRING,
    grade STRING,
    hire_dt DATE,
    termination_dt DATE,
    manager_id STRING,
    annual_salary DECIMAL(18,2),
    employment_type STRING,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (employee_id)
COMMENT 'Raw Workday HCM extract (CSV)';

COPY INTO ins_dwh.ingestion_corporate.raw_employee
FROM (
  SELECT
    CAST(employee_id AS STRING) AS employee_id,
    CAST(first_name AS STRING) AS first_name,
    CAST(last_name AS STRING) AS last_name,
    CAST(email AS STRING) AS email,
    CAST(org_unit_id AS STRING) AS org_unit_id,
    CAST(cost_centre_cd AS STRING) AS cost_centre_cd,
    CAST(job_title AS STRING) AS job_title,
    CAST(grade AS STRING) AS grade,
    CAST(hire_dt AS DATE) AS hire_dt,
    CAST(termination_dt AS DATE) AS termination_dt,
    CAST(manager_id AS STRING) AS manager_id,
    CAST(annual_salary AS DECIMAL(18,2)) AS annual_salary,
    CAST(employment_type AS STRING) AS employment_type,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_corporate/raw_employee/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
