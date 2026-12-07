CREATE OR REPLACE TABLE ins_dwh.insights_policy.policy_inforce_snapshot (
    snapshot_date DATE,
    product_line STRING,
    state_cd STRING,
    inforce_count INT,
    total_sum_insured DECIMAL(18,2),
    avg_term_months DECIMAL(9,2),
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
PARTITIONED BY (snapshot_date)
COMMENT 'Insurance-Policy insights table';

COPY INTO ins_dwh.insights_policy.policy_inforce_snapshot
FROM (
  SELECT
    CAST(snapshot_date AS DATE) AS snapshot_date,
    CAST(product_line AS STRING) AS product_line,
    CAST(state_cd AS STRING) AS state_cd,
    CAST(inforce_count AS INT) AS inforce_count,
    CAST(total_sum_insured AS DECIMAL(18,2)) AS total_sum_insured,
    CAST(avg_term_months AS DECIMAL(9,2)) AS avg_term_months,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/insights_policy/policy_inforce_snapshot/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
