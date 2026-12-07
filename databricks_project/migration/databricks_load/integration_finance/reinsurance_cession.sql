CREATE OR REPLACE TABLE ins_dwh.integration_finance.reinsurance_cession (
    treaty_id STRING,
    treaty_type STRING,
    reinsurer_name STRING,
    product_line STRING,
    accounting_period STRING,
    ceded_premium DECIMAL(18,2),
    ceded_claims DECIMAL(18,2),
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (accounting_period)
COMMENT 'Insurance-Finance integration table';

COPY INTO ins_dwh.integration_finance.reinsurance_cession
FROM (
  SELECT
    CAST(treaty_id AS STRING) AS treaty_id,
    CAST(treaty_type AS STRING) AS treaty_type,
    CAST(reinsurer_name AS STRING) AS reinsurer_name,
    CAST(product_line AS STRING) AS product_line,
    CAST(accounting_period AS STRING) AS accounting_period,
    CAST(ceded_premium AS DECIMAL(18,2)) AS ceded_premium,
    CAST(ceded_claims AS DECIMAL(18,2)) AS ceded_claims,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_finance/reinsurance_cession/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
