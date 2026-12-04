CREATE OR REPLACE TABLE ins_dwh.insights_claims.claims_loss_triangle (
    product_line STRING,
    accident_year INT,
    development_month INT,
    incremental_paid DECIMAL(18,2),
    cumulative_paid DECIMAL(18,2),
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (product_line, accident_year)
COMMENT 'Insurance-Claims insights table';

COPY INTO ins_dwh.insights_claims.claims_loss_triangle
FROM (
  SELECT
    CAST(product_line AS STRING) AS product_line,
    CAST(accident_year AS INT) AS accident_year,
    CAST(development_month AS INT) AS development_month,
    CAST(incremental_paid AS DECIMAL(18,2)) AS incremental_paid,
    CAST(cumulative_paid AS DECIMAL(18,2)) AS cumulative_paid,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/insights_claims/claims_loss_triangle/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
