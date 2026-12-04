CREATE OR REPLACE TABLE ins_dwh.integration_policy.policy_coverage (
    policy_no STRING,
    coverage_cd STRING,
    coverage_desc STRING,
    limit_amt DECIMAL(18,2),
    deductible_amt DECIMAL(18,2),
    annual_premium DECIMAL(18,2),
    effective_date DATE,
    expiry_date DATE,
    coverage_days INT,
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (policy_no)
COMMENT 'Insurance-Policy integration table';

COPY INTO ins_dwh.integration_policy.policy_coverage
FROM (
  SELECT
    CAST(policy_no AS STRING) AS policy_no,
    CAST(coverage_cd AS STRING) AS coverage_cd,
    CAST(coverage_desc AS STRING) AS coverage_desc,
    CAST(limit_amt AS DECIMAL(18,2)) AS limit_amt,
    CAST(deductible_amt AS DECIMAL(18,2)) AS deductible_amt,
    CAST(annual_premium AS DECIMAL(18,2)) AS annual_premium,
    CAST(effective_date AS DATE) AS effective_date,
    CAST(expiry_date AS DATE) AS expiry_date,
    CAST(coverage_days AS INT) AS coverage_days,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_policy/policy_coverage/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
