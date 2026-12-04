CREATE OR REPLACE TABLE ins_dwh.integration_corporate.dim_employee (
    employee_id STRING,
    full_name STRING,
    email STRING,
    org_unit_id STRING,
    cost_centre_cd STRING,
    job_title STRING,
    grade STRING,
    hire_date DATE,
    termination_date DATE,
    is_active BOOLEAN,
    tenure_years DECIMAL(9,2),
    manager_id STRING,
    salary_band STRING,
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (employee_id)
COMMENT 'Insurance-Corporate integration table';

COPY INTO ins_dwh.integration_corporate.dim_employee
FROM (
  SELECT
    CAST(employee_id AS STRING) AS employee_id,
    CAST(full_name AS STRING) AS full_name,
    CAST(email AS STRING) AS email,
    CAST(org_unit_id AS STRING) AS org_unit_id,
    CAST(cost_centre_cd AS STRING) AS cost_centre_cd,
    CAST(job_title AS STRING) AS job_title,
    CAST(grade AS STRING) AS grade,
    CAST(hire_date AS DATE) AS hire_date,
    CAST(termination_date AS DATE) AS termination_date,
    CAST(is_active AS BOOLEAN) AS is_active,
    CAST(tenure_years AS DECIMAL(9,2)) AS tenure_years,
    CAST(manager_id AS STRING) AS manager_id,
    CAST(salary_band AS STRING) AS salary_band,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_corporate/dim_employee/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
