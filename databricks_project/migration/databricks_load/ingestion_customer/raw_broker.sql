CREATE OR REPLACE TABLE ins_dwh.ingestion_customer.raw_broker (
    broker_id STRING,
    broker_name STRING,
    licence_no STRING,
    agency_cd STRING,
    region_cd STRING,
    commission_tier STRING,
    active_flag STRING,
    onboard_dt STRING,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
COMMENT 'Raw Broker Portal extract (CSV)';

COPY INTO ins_dwh.ingestion_customer.raw_broker
FROM (
  SELECT
    CAST(broker_id AS STRING) AS broker_id,
    CAST(broker_name AS STRING) AS broker_name,
    CAST(licence_no AS STRING) AS licence_no,
    CAST(agency_cd AS STRING) AS agency_cd,
    CAST(region_cd AS STRING) AS region_cd,
    CAST(commission_tier AS STRING) AS commission_tier,
    CAST(active_flag AS STRING) AS active_flag,
    CAST(onboard_dt AS STRING) AS onboard_dt,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_customer/raw_broker/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
