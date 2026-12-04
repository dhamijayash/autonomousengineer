CREATE OR REPLACE TABLE ins_dwh.ingestion_policy.raw_policy_coverage (
    policy_no STRING,
    coverage_cd STRING,
    coverage_desc STRING,
    limit_amt DECIMAL(18,2),
    deductible_amt DECIMAL(18,2),
    premium_amt DECIMAL(18,2),
    effective_dt DATE,
    expiry_dt DATE,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (policy_no)
COMMENT 'Raw Guidewire PolicyCenter extract (PARQUET)';

COPY INTO ins_dwh.ingestion_policy.raw_policy_coverage
FROM (
  SELECT
    CAST(policy_no AS STRING) AS policy_no,
    CAST(coverage_cd AS STRING) AS coverage_cd,
    CAST(coverage_desc AS STRING) AS coverage_desc,
    CAST(limit_amt AS DECIMAL(18,2)) AS limit_amt,
    CAST(deductible_amt AS DECIMAL(18,2)) AS deductible_amt,
    CAST(premium_amt AS DECIMAL(18,2)) AS premium_amt,
    CAST(effective_dt AS DATE) AS effective_dt,
    CAST(expiry_dt AS DATE) AS expiry_dt,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_policy/raw_policy_coverage/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
