CREATE OR REPLACE TABLE ins_dwh.insights_legal_risk.claims_fraud_exposure (
    month_start DATE,
    product_line STRING,
    loss_cause STRING,
    claims_reported INT,
    alerts_raised INT,
    confirmed_fraud INT,
    fraud_rate_pct DECIMAL(9,4),
    confirmed_fraud_incurred DECIMAL(18,2),
    litigated_claims INT,
    litigation_exposure DECIMAL(18,2),
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (month_start)
COMMENT 'Insurance-Legal & Risk insights table';

COPY INTO ins_dwh.insights_legal_risk.claims_fraud_exposure
FROM (
  SELECT
    CAST(month_start AS DATE) AS month_start,
    CAST(product_line AS STRING) AS product_line,
    CAST(loss_cause AS STRING) AS loss_cause,
    CAST(claims_reported AS INT) AS claims_reported,
    CAST(alerts_raised AS INT) AS alerts_raised,
    CAST(confirmed_fraud AS INT) AS confirmed_fraud,
    CAST(fraud_rate_pct AS DECIMAL(9,4)) AS fraud_rate_pct,
    CAST(confirmed_fraud_incurred AS DECIMAL(18,2)) AS confirmed_fraud_incurred,
    CAST(litigated_claims AS INT) AS litigated_claims,
    CAST(litigation_exposure AS DECIMAL(18,2)) AS litigation_exposure,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/insights_legal_risk/claims_fraud_exposure/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
