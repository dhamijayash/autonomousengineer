CREATE OR REPLACE TABLE ins_dwh.ingestion_claims.raw_claim_transaction (
    claim_txn_id STRING,
    claim_no STRING,
    txn_type STRING,
    txn_dt DATE,
    amount DECIMAL(18,2),
    currency_cd STRING,
    payee_party_id STRING,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (txn_dt, claim_no)
COMMENT 'Raw Guidewire ClaimCenter extract (CSV)';

COPY INTO ins_dwh.ingestion_claims.raw_claim_transaction
FROM (
  SELECT
    CAST(claim_txn_id AS STRING) AS claim_txn_id,
    CAST(claim_no AS STRING) AS claim_no,
    CAST(txn_type AS STRING) AS txn_type,
    CAST(txn_dt AS DATE) AS txn_dt,
    CAST(amount AS DECIMAL(18,2)) AS amount,
    CAST(currency_cd AS STRING) AS currency_cd,
    CAST(payee_party_id AS STRING) AS payee_party_id,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_claims/raw_claim_transaction/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
