CREATE OR REPLACE TABLE ins_dwh.ingestion_policy.raw_premium_transaction (
    txn_id STRING,
    policy_no STRING,
    txn_type STRING,
    txn_dt DATE,
    effective_dt DATE,
    gross_premium DECIMAL(18,2),
    tax_amt DECIMAL(18,2),
    commission_amt DECIMAL(18,2),
    currency_cd STRING,
    updated_ts TIMESTAMP,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (txn_dt, policy_no)
COMMENT 'Raw Guidewire BillingCenter extract (PARQUET)';

COPY INTO ins_dwh.ingestion_policy.raw_premium_transaction
FROM (
  SELECT
    CAST(txn_id AS STRING) AS txn_id,
    CAST(policy_no AS STRING) AS policy_no,
    CAST(txn_type AS STRING) AS txn_type,
    CAST(txn_dt AS DATE) AS txn_dt,
    CAST(effective_dt AS DATE) AS effective_dt,
    CAST(gross_premium AS DECIMAL(18,2)) AS gross_premium,
    CAST(tax_amt AS DECIMAL(18,2)) AS tax_amt,
    CAST(commission_amt AS DECIMAL(18,2)) AS commission_amt,
    CAST(currency_cd AS STRING) AS currency_cd,
    CAST(updated_ts AS TIMESTAMP) AS updated_ts,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_policy/raw_premium_transaction/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
