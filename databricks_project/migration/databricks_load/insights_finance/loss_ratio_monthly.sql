CREATE OR REPLACE TABLE ins_dwh.insights_finance.loss_ratio_monthly (
    accounting_period STRING,
    product_line STRING,
    gross_written_premium DECIMAL(18,2),
    gross_incurred DECIMAL(18,2),
    ceded_premium DECIMAL(18,2),
    ceded_claims DECIMAL(18,2),
    net_premium DECIMAL(18,2),
    net_incurred DECIMAL(18,2),
    gross_loss_ratio DECIMAL(9,4),
    net_loss_ratio DECIMAL(9,4),
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (accounting_period)
COMMENT 'Insurance-Finance insights table';

COPY INTO ins_dwh.insights_finance.loss_ratio_monthly
FROM (
  SELECT
    CAST(accounting_period AS STRING) AS accounting_period,
    CAST(product_line AS STRING) AS product_line,
    CAST(gross_written_premium AS DECIMAL(18,2)) AS gross_written_premium,
    CAST(gross_incurred AS DECIMAL(18,2)) AS gross_incurred,
    CAST(ceded_premium AS DECIMAL(18,2)) AS ceded_premium,
    CAST(ceded_claims AS DECIMAL(18,2)) AS ceded_claims,
    CAST(net_premium AS DECIMAL(18,2)) AS net_premium,
    CAST(net_incurred AS DECIMAL(18,2)) AS net_incurred,
    CAST(gross_loss_ratio AS DECIMAL(9,4)) AS gross_loss_ratio,
    CAST(net_loss_ratio AS DECIMAL(9,4)) AS net_loss_ratio,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/insights_finance/loss_ratio_monthly/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
