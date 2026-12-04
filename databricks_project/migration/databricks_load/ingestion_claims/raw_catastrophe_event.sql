CREATE OR REPLACE TABLE ins_dwh.ingestion_claims.raw_catastrophe_event (
    cat_cd STRING,
    cat_name STRING,
    event_start_dt DATE,
    event_end_dt DATE,
    region STRING,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
COMMENT 'Raw Cat Modelling (RMS) extract (CSV)';

COPY INTO ins_dwh.ingestion_claims.raw_catastrophe_event
FROM (
  SELECT
    CAST(cat_cd AS STRING) AS cat_cd,
    CAST(cat_name AS STRING) AS cat_name,
    CAST(event_start_dt AS DATE) AS event_start_dt,
    CAST(event_end_dt AS DATE) AS event_end_dt,
    CAST(region AS STRING) AS region,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_claims/raw_catastrophe_event/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
