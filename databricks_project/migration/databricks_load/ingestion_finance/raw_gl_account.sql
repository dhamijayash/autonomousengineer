CREATE OR REPLACE TABLE ins_dwh.ingestion_finance.raw_gl_account (
    account_cd STRING,
    account_name STRING,
    account_type STRING,
    parent_account_cd STRING,
    is_active STRING,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
COMMENT 'Raw Oracle EBS General Ledger extract (CSV)';

COPY INTO ins_dwh.ingestion_finance.raw_gl_account
FROM (
  SELECT
    CAST(account_cd AS STRING) AS account_cd,
    CAST(account_name AS STRING) AS account_name,
    CAST(account_type AS STRING) AS account_type,
    CAST(parent_account_cd AS STRING) AS parent_account_cd,
    CAST(is_active AS STRING) AS is_active,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_finance/raw_gl_account/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
