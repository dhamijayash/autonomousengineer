CREATE OR REPLACE TABLE ins_dwh.ingestion_policy.raw_endorsement (
    endorsement_id STRING,
    policy_no STRING,
    endorsement_type STRING,
    endorsement_dt DATE,
    premium_delta DECIMAL(18,2),
    payload STRING,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (endorsement_dt, policy_no)
COMMENT 'Raw Guidewire PolicyCenter extract (JSON)';

COPY INTO ins_dwh.ingestion_policy.raw_endorsement
FROM (
  SELECT
    CAST(endorsement_id AS STRING) AS endorsement_id,
    CAST(policy_no AS STRING) AS policy_no,
    CAST(endorsement_type AS STRING) AS endorsement_type,
    CAST(endorsement_dt AS DATE) AS endorsement_dt,
    CAST(premium_delta AS DECIMAL(18,2)) AS premium_delta,
    CAST(payload AS STRING) AS payload,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_policy/raw_endorsement/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
