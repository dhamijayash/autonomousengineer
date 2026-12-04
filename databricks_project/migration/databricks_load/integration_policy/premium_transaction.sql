CREATE OR REPLACE TABLE ins_dwh.integration_policy.premium_transaction (
    txn_id STRING NOT NULL,
    policy_no STRING,
    txn_type STRING,
    txn_date DATE,
    effective_date DATE,
    accounting_period STRING,
    gross_written_premium DECIMAL(18,2),
    tax_amt DECIMAL(18,2),
    commission_amt DECIMAL(18,2),
    net_premium DECIMAL(18,2),
    currency_cd STRING,
    source_updated_ts TIMESTAMP,
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (txn_date, policy_no)
COMMENT 'Insurance-Policy integration table';

COPY INTO ins_dwh.integration_policy.premium_transaction
FROM (
  SELECT
    CAST(txn_id AS STRING) AS txn_id,
    CAST(policy_no AS STRING) AS policy_no,
    CAST(txn_type AS STRING) AS txn_type,
    CAST(txn_date AS DATE) AS txn_date,
    CAST(effective_date AS DATE) AS effective_date,
    CAST(accounting_period AS STRING) AS accounting_period,
    CAST(gross_written_premium AS DECIMAL(18,2)) AS gross_written_premium,
    CAST(tax_amt AS DECIMAL(18,2)) AS tax_amt,
    CAST(commission_amt AS DECIMAL(18,2)) AS commission_amt,
    CAST(net_premium AS DECIMAL(18,2)) AS net_premium,
    CAST(currency_cd AS STRING) AS currency_cd,
    CAST(source_updated_ts AS TIMESTAMP) AS source_updated_ts,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_policy/premium_transaction/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
