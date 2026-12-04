CREATE OR REPLACE TABLE ins_dwh.integration_claims.claim (
    claim_no STRING NOT NULL,
    policy_no STRING,
    loss_date DATE,
    reported_date DATE,
    report_lag_days INT,
    claim_status STRING,
    loss_cause STRING,
    loss_state_cd STRING,
    claimant_party_id STRING,
    adjuster_id STRING,
    catastrophe_cd STRING,
    catastrophe_name STRING,
    is_catastrophe BOOLEAN,
    total_paid DECIMAL(18,2),
    total_reserve DECIMAL(18,2),
    total_recovery DECIMAL(18,2),
    total_incurred DECIMAL(18,2),
    is_open BOOLEAN,
    source_updated_ts TIMESTAMP,
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (loss_date, claim_no)
COMMENT 'Insurance-Claims integration table';

COPY INTO ins_dwh.integration_claims.claim
FROM (
  SELECT
    CAST(claim_no AS STRING) AS claim_no,
    CAST(policy_no AS STRING) AS policy_no,
    CAST(loss_date AS DATE) AS loss_date,
    CAST(reported_date AS DATE) AS reported_date,
    CAST(report_lag_days AS INT) AS report_lag_days,
    CAST(claim_status AS STRING) AS claim_status,
    CAST(loss_cause AS STRING) AS loss_cause,
    CAST(loss_state_cd AS STRING) AS loss_state_cd,
    CAST(claimant_party_id AS STRING) AS claimant_party_id,
    CAST(adjuster_id AS STRING) AS adjuster_id,
    CAST(catastrophe_cd AS STRING) AS catastrophe_cd,
    CAST(catastrophe_name AS STRING) AS catastrophe_name,
    CAST(is_catastrophe AS BOOLEAN) AS is_catastrophe,
    CAST(total_paid AS DECIMAL(18,2)) AS total_paid,
    CAST(total_reserve AS DECIMAL(18,2)) AS total_reserve,
    CAST(total_recovery AS DECIMAL(18,2)) AS total_recovery,
    CAST(total_incurred AS DECIMAL(18,2)) AS total_incurred,
    CAST(is_open AS BOOLEAN) AS is_open,
    CAST(source_updated_ts AS TIMESTAMP) AS source_updated_ts,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_claims/claim/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
