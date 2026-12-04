CREATE OR REPLACE TABLE ins_dwh.ingestion_finance.raw_reinsurance_treaty (
    treaty_id STRING,
    treaty_type STRING,
    reinsurer_name STRING,
    product_cd STRING,
    cession_pct DECIMAL(9,4),
    retention_amt DECIMAL(18,2),
    limit_amt DECIMAL(18,2),
    start_dt DATE,
    end_dt DATE,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
COMMENT 'Raw SICS Reinsurance extract (PARQUET)';

COPY INTO ins_dwh.ingestion_finance.raw_reinsurance_treaty
FROM (
  SELECT
    CAST(treaty_id AS STRING) AS treaty_id,
    CAST(treaty_type AS STRING) AS treaty_type,
    CAST(reinsurer_name AS STRING) AS reinsurer_name,
    CAST(product_cd AS STRING) AS product_cd,
    CAST(cession_pct AS DECIMAL(9,4)) AS cession_pct,
    CAST(retention_amt AS DECIMAL(18,2)) AS retention_amt,
    CAST(limit_amt AS DECIMAL(18,2)) AS limit_amt,
    CAST(start_dt AS DATE) AS start_dt,
    CAST(end_dt AS DATE) AS end_dt,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_finance/raw_reinsurance_treaty/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
