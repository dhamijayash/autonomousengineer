CREATE OR REPLACE TABLE ins_dwh.ingestion_finance.raw_fx_rate (
    currency_cd STRING,
    rate_dt DATE,
    rate_to_aud DECIMAL(18,8),
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
COMMENT 'Raw Treasury (Bloomberg) extract (CSV)';

COPY INTO ins_dwh.ingestion_finance.raw_fx_rate
FROM (
  SELECT
    CAST(currency_cd AS STRING) AS currency_cd,
    CAST(rate_dt AS DATE) AS rate_dt,
    CAST(rate_to_aud AS DECIMAL(18,8)) AS rate_to_aud,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_finance/raw_fx_rate/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
