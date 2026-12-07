CREATE OR REPLACE TABLE ins_dwh.ingestion_corporate.raw_org_unit (
    org_unit_id STRING,
    org_unit_name STRING,
    parent_org_unit_id STRING,
    division STRING,
    head_employee_id STRING,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
COMMENT 'Raw Workday HCM extract (CSV)';

COPY INTO ins_dwh.ingestion_corporate.raw_org_unit
FROM (
  SELECT
    CAST(org_unit_id AS STRING) AS org_unit_id,
    CAST(org_unit_name AS STRING) AS org_unit_name,
    CAST(parent_org_unit_id AS STRING) AS parent_org_unit_id,
    CAST(division AS STRING) AS division,
    CAST(head_employee_id AS STRING) AS head_employee_id,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_corporate/raw_org_unit/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
