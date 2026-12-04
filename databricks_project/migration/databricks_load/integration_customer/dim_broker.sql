CREATE OR REPLACE TABLE ins_dwh.integration_customer.dim_broker (
    broker_id STRING,
    broker_name STRING,
    licence_no STRING,
    agency_cd STRING,
    region_cd STRING,
    commission_tier SMALLINT,
    is_active BOOLEAN,
    onboard_date DATE,
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
COMMENT 'Insurance-Customer integration table';

COPY INTO ins_dwh.integration_customer.dim_broker
FROM (
  SELECT
    CAST(broker_id AS STRING) AS broker_id,
    CAST(broker_name AS STRING) AS broker_name,
    CAST(licence_no AS STRING) AS licence_no,
    CAST(agency_cd AS STRING) AS agency_cd,
    CAST(region_cd AS STRING) AS region_cd,
    CAST(commission_tier AS SMALLINT) AS commission_tier,
    CAST(is_active AS BOOLEAN) AS is_active,
    CAST(onboard_date AS DATE) AS onboard_date,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_customer/dim_broker/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
