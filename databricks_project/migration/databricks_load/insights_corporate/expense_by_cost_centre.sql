CREATE OR REPLACE TABLE ins_dwh.insights_corporate.expense_by_cost_centre (
    accounting_period STRING,
    cost_centre_cd STRING,
    cost_centre_name STRING,
    division STRING,
    actual_expense DECIMAL(18,2),
    monthly_budget DECIMAL(18,2),
    variance_amt DECIMAL(18,2),
    variance_pct DECIMAL(9,4),
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (accounting_period)
COMMENT 'Insurance-Corporate insights table';

COPY INTO ins_dwh.insights_corporate.expense_by_cost_centre
FROM (
  SELECT
    CAST(accounting_period AS STRING) AS accounting_period,
    CAST(cost_centre_cd AS STRING) AS cost_centre_cd,
    CAST(cost_centre_name AS STRING) AS cost_centre_name,
    CAST(division AS STRING) AS division,
    CAST(actual_expense AS DECIMAL(18,2)) AS actual_expense,
    CAST(monthly_budget AS DECIMAL(18,2)) AS monthly_budget,
    CAST(variance_amt AS DECIMAL(18,2)) AS variance_amt,
    CAST(variance_pct AS DECIMAL(9,4)) AS variance_pct,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/insights_corporate/expense_by_cost_centre/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
