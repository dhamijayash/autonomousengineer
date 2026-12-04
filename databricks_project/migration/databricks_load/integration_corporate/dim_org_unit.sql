CREATE OR REPLACE TABLE ins_dwh.integration_corporate.dim_org_unit (
    org_unit_id STRING,
    org_unit_name STRING,
    parent_org_unit_id STRING,
    division STRING,
    org_level INT,
    org_path STRING,
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
COMMENT 'Insurance-Corporate integration table';

COPY INTO ins_dwh.integration_corporate.dim_org_unit
FROM (
  SELECT
    CAST(org_unit_id AS STRING) AS org_unit_id,
    CAST(org_unit_name AS STRING) AS org_unit_name,
    CAST(parent_org_unit_id AS STRING) AS parent_org_unit_id,
    CAST(division AS STRING) AS division,
    CAST(org_level AS INT) AS org_level,
    CAST(org_path AS STRING) AS org_path,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_corporate/dim_org_unit/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
