CREATE OR REPLACE TABLE ins_dwh.ingestion_claims.raw_claim_reserve (
    claim_no STRING,
    reserve_type STRING,
    reserve_amt DECIMAL(18,2),
    valuation_dt DATE,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (valuation_dt, claim_no)
COMMENT 'Raw Guidewire ClaimCenter extract (CSV)';

COPY INTO ins_dwh.ingestion_claims.raw_claim_reserve
FROM (
  SELECT
    CAST(claim_no AS STRING) AS claim_no,
    CAST(reserve_type AS STRING) AS reserve_type,
    CAST(reserve_amt AS DECIMAL(18,2)) AS reserve_amt,
    CAST(valuation_dt AS DATE) AS valuation_dt,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_claims/raw_claim_reserve/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
