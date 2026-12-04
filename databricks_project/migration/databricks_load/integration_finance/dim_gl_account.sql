CREATE OR REPLACE TABLE ins_dwh.integration_finance.dim_gl_account (
    account_cd STRING,
    account_name STRING,
    account_type STRING,
    parent_account_cd STRING,
    account_level INT,
    account_path STRING,
    is_active BOOLEAN,
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
COMMENT 'Insurance-Finance integration table';

COPY INTO ins_dwh.integration_finance.dim_gl_account
FROM (
  SELECT
    CAST(account_cd AS STRING) AS account_cd,
    CAST(account_name AS STRING) AS account_name,
    CAST(account_type AS STRING) AS account_type,
    CAST(parent_account_cd AS STRING) AS parent_account_cd,
    CAST(account_level AS INT) AS account_level,
    CAST(account_path AS STRING) AS account_path,
    CAST(is_active AS BOOLEAN) AS is_active,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_finance/dim_gl_account/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
