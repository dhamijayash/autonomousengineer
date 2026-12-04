CREATE OR REPLACE TABLE ins_dwh.integration_claims.claim_transaction (
    claim_txn_id STRING,
    claim_no STRING,
    txn_type STRING,
    txn_date DATE,
    accounting_period STRING,
    paid_amt DECIMAL(18,2),
    reserve_movement_amt DECIMAL(18,2),
    recovery_amt DECIMAL(18,2),
    currency_cd STRING,
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (txn_date, claim_no)
COMMENT 'Insurance-Claims integration table';

COPY INTO ins_dwh.integration_claims.claim_transaction
FROM (
  SELECT
    CAST(claim_txn_id AS STRING) AS claim_txn_id,
    CAST(claim_no AS STRING) AS claim_no,
    CAST(txn_type AS STRING) AS txn_type,
    CAST(txn_date AS DATE) AS txn_date,
    CAST(accounting_period AS STRING) AS accounting_period,
    CAST(paid_amt AS DECIMAL(18,2)) AS paid_amt,
    CAST(reserve_movement_amt AS DECIMAL(18,2)) AS reserve_movement_amt,
    CAST(recovery_amt AS DECIMAL(18,2)) AS recovery_amt,
    CAST(currency_cd AS STRING) AS currency_cd,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_claims/claim_transaction/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
