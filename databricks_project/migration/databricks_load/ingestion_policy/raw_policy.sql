CREATE OR REPLACE TABLE ins_dwh.ingestion_policy.raw_policy (
    policy_no STRING,
    product_cd STRING,
    party_id STRING,
    broker_id STRING,
    inception_dt STRING,
    expiry_dt STRING,
    status_cd STRING,
    sum_insured DECIMAL(18,2),
    currency_cd STRING,
    channel_cd STRING,
    state_cd STRING,
    source_system STRING,
    updated_ts TIMESTAMP,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (updated_ts, policy_no)
COMMENT 'Raw Guidewire PolicyCenter extract (CSV)';

COPY INTO ins_dwh.ingestion_policy.raw_policy
FROM (
  SELECT
    CAST(policy_no AS STRING) AS policy_no,
    CAST(product_cd AS STRING) AS product_cd,
    CAST(party_id AS STRING) AS party_id,
    CAST(broker_id AS STRING) AS broker_id,
    CAST(inception_dt AS STRING) AS inception_dt,
    CAST(expiry_dt AS STRING) AS expiry_dt,
    CAST(status_cd AS STRING) AS status_cd,
    CAST(sum_insured AS DECIMAL(18,2)) AS sum_insured,
    CAST(currency_cd AS STRING) AS currency_cd,
    CAST(channel_cd AS STRING) AS channel_cd,
    CAST(state_cd AS STRING) AS state_cd,
    CAST(source_system AS STRING) AS source_system,
    CAST(updated_ts AS TIMESTAMP) AS updated_ts,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_policy/raw_policy/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
