CREATE OR REPLACE TABLE ins_dwh.insights_claims.claims_kpi_daily (
    kpi_date DATE,
    product_line STRING,
    loss_state_cd STRING,
    new_claims INT,
    closed_claims INT,
    open_claims INT,
    paid_amt DECIMAL(18,2),
    incurred_amt DECIMAL(18,2),
    avg_report_lag_days DECIMAL(9,2),
    cat_claim_pct DECIMAL(9,4),
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (kpi_date)
COMMENT 'Insurance-Claims insights table';

COPY INTO ins_dwh.insights_claims.claims_kpi_daily
FROM (
  SELECT
    CAST(kpi_date AS DATE) AS kpi_date,
    CAST(product_line AS STRING) AS product_line,
    CAST(loss_state_cd AS STRING) AS loss_state_cd,
    CAST(new_claims AS INT) AS new_claims,
    CAST(closed_claims AS INT) AS closed_claims,
    CAST(open_claims AS INT) AS open_claims,
    CAST(paid_amt AS DECIMAL(18,2)) AS paid_amt,
    CAST(incurred_amt AS DECIMAL(18,2)) AS incurred_amt,
    CAST(avg_report_lag_days AS DECIMAL(9,2)) AS avg_report_lag_days,
    CAST(cat_claim_pct AS DECIMAL(9,4)) AS cat_claim_pct,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/insights_claims/claims_kpi_daily/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
