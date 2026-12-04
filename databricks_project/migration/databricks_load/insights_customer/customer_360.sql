CREATE OR REPLACE TABLE ins_dwh.insights_customer.customer_360 (
    party_id STRING,
    full_name STRING,
    age_band STRING,
    primary_state_cd STRING,
    active_policy_count INT,
    total_written_premium DECIMAL(18,2),
    open_claim_count INT,
    total_claims_incurred DECIMAL(18,2),
    lifetime_loss_ratio DECIMAL(9,4),
    tenure_years INT,
    customer_segment STRING,
    as_of_date DATE,
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (as_of_date, party_id)
COMMENT 'Insurance-Customer insights table';

COPY INTO ins_dwh.insights_customer.customer_360
FROM (
  SELECT
    CAST(party_id AS STRING) AS party_id,
    CAST(full_name AS STRING) AS full_name,
    CAST(age_band AS STRING) AS age_band,
    CAST(primary_state_cd AS STRING) AS primary_state_cd,
    CAST(active_policy_count AS INT) AS active_policy_count,
    CAST(total_written_premium AS DECIMAL(18,2)) AS total_written_premium,
    CAST(open_claim_count AS INT) AS open_claim_count,
    CAST(total_claims_incurred AS DECIMAL(18,2)) AS total_claims_incurred,
    CAST(lifetime_loss_ratio AS DECIMAL(9,4)) AS lifetime_loss_ratio,
    CAST(tenure_years AS INT) AS tenure_years,
    CAST(customer_segment AS STRING) AS customer_segment,
    CAST(as_of_date AS DATE) AS as_of_date,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/insights_customer/customer_360/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
