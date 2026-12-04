CREATE OR REPLACE TABLE ins_dwh.integration_claims.claim_reserve_snapshot (
    claim_no STRING,
    valuation_date DATE,
    indemnity_reserve DECIMAL(18,2),
    expense_reserve DECIMAL(18,2),
    total_reserve DECIMAL(18,2),
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (valuation_date, claim_no)
COMMENT 'Insurance-Claims integration table';

COPY INTO ins_dwh.integration_claims.claim_reserve_snapshot
FROM (
  SELECT
    CAST(claim_no AS STRING) AS claim_no,
    CAST(valuation_date AS DATE) AS valuation_date,
    CAST(indemnity_reserve AS DECIMAL(18,2)) AS indemnity_reserve,
    CAST(expense_reserve AS DECIMAL(18,2)) AS expense_reserve,
    CAST(total_reserve AS DECIMAL(18,2)) AS total_reserve,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_claims/claim_reserve_snapshot/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
