CREATE OR REPLACE TABLE ins_dwh.ingestion_corporate.raw_cost_centre (
    cost_centre_cd STRING,
    cost_centre_name STRING,
    org_unit_id STRING,
    budget_owner_id STRING,
    annual_budget DECIMAL(18,2),
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
COMMENT 'Raw Oracle EBS General Ledger extract (CSV)';

COPY INTO ins_dwh.ingestion_corporate.raw_cost_centre
FROM (
  SELECT
    CAST(cost_centre_cd AS STRING) AS cost_centre_cd,
    CAST(cost_centre_name AS STRING) AS cost_centre_name,
    CAST(org_unit_id AS STRING) AS org_unit_id,
    CAST(budget_owner_id AS STRING) AS budget_owner_id,
    CAST(annual_budget AS DECIMAL(18,2)) AS annual_budget,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_corporate/raw_cost_centre/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
