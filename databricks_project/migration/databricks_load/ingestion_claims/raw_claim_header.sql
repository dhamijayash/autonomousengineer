CREATE OR REPLACE TABLE ins_dwh.ingestion_claims.raw_claim_header (
    claim_no STRING,
    policy_no STRING,
    loss_dt DATE,
    reported_dt DATE,
    claim_status STRING,
    loss_cause_cd STRING,
    loss_state_cd STRING,
    claimant_party_id STRING,
    adjuster_id STRING,
    catastrophe_cd STRING,
    description STRING,
    updated_ts TIMESTAMP,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (updated_ts, claim_no)
COMMENT 'Raw Guidewire ClaimCenter extract (JSON)';

COPY INTO ins_dwh.ingestion_claims.raw_claim_header
FROM (
  SELECT
    CAST(claim_no AS STRING) AS claim_no,
    CAST(policy_no AS STRING) AS policy_no,
    CAST(loss_dt AS DATE) AS loss_dt,
    CAST(reported_dt AS DATE) AS reported_dt,
    CAST(claim_status AS STRING) AS claim_status,
    CAST(loss_cause_cd AS STRING) AS loss_cause_cd,
    CAST(loss_state_cd AS STRING) AS loss_state_cd,
    CAST(claimant_party_id AS STRING) AS claimant_party_id,
    CAST(adjuster_id AS STRING) AS adjuster_id,
    CAST(catastrophe_cd AS STRING) AS catastrophe_cd,
    CAST(description AS STRING) AS description,
    CAST(updated_ts AS TIMESTAMP) AS updated_ts,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_claims/raw_claim_header/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
