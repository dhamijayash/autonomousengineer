CREATE OR REPLACE TABLE ins_dwh.integration_corporate.dim_cost_centre (
    cost_centre_cd STRING,
    cost_centre_name STRING,
    org_unit_id STRING,
    division STRING,
    annual_budget DECIMAL(18,2),
    monthly_budget DECIMAL(18,2),
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
COMMENT 'Insurance-Corporate integration table';

COPY INTO ins_dwh.integration_corporate.dim_cost_centre
FROM (
  SELECT
    CAST(cost_centre_cd AS STRING) AS cost_centre_cd,
    CAST(cost_centre_name AS STRING) AS cost_centre_name,
    CAST(org_unit_id AS STRING) AS org_unit_id,
    CAST(division AS STRING) AS division,
    CAST(annual_budget AS DECIMAL(18,2)) AS annual_budget,
    CAST(monthly_budget AS DECIMAL(18,2)) AS monthly_budget,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_corporate/dim_cost_centre/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
