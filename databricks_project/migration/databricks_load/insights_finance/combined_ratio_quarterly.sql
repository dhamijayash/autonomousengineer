CREATE OR REPLACE TABLE ins_dwh.insights_finance.combined_ratio_quarterly (
    fiscal_quarter STRING,
    product_line STRING,
    net_premium DECIMAL(18,2),
    net_incurred DECIMAL(18,2),
    allocated_expenses DECIMAL(18,2),
    loss_ratio DECIMAL(9,4),
    expense_ratio DECIMAL(9,4),
    combined_ratio DECIMAL(9,4),
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (fiscal_quarter)
COMMENT 'Insurance-Finance insights table';

COPY INTO ins_dwh.insights_finance.combined_ratio_quarterly
FROM (
  SELECT
    CAST(fiscal_quarter AS STRING) AS fiscal_quarter,
    CAST(product_line AS STRING) AS product_line,
    CAST(net_premium AS DECIMAL(18,2)) AS net_premium,
    CAST(net_incurred AS DECIMAL(18,2)) AS net_incurred,
    CAST(allocated_expenses AS DECIMAL(18,2)) AS allocated_expenses,
    CAST(loss_ratio AS DECIMAL(9,4)) AS loss_ratio,
    CAST(expense_ratio AS DECIMAL(9,4)) AS expense_ratio,
    CAST(combined_ratio AS DECIMAL(9,4)) AS combined_ratio,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/insights_finance/combined_ratio_quarterly/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
