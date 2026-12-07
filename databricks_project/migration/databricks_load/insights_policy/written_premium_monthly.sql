CREATE OR REPLACE TABLE ins_dwh.insights_policy.written_premium_monthly (
    accounting_period STRING,
    product_line STRING,
    state_cd STRING,
    channel STRING,
    policy_count INT,
    gross_written_premium DECIMAL(18,2),
    net_premium DECIMAL(18,2),
    commission_amt DECIMAL(18,2),
    avg_premium DECIMAL(18,2),
    gwp_yoy_growth_pct DECIMAL(9,4),
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (accounting_period)
COMMENT 'Insurance-Policy insights table';

COPY INTO ins_dwh.insights_policy.written_premium_monthly
FROM (
  SELECT
    CAST(accounting_period AS STRING) AS accounting_period,
    CAST(product_line AS STRING) AS product_line,
    CAST(state_cd AS STRING) AS state_cd,
    CAST(channel AS STRING) AS channel,
    CAST(policy_count AS INT) AS policy_count,
    CAST(gross_written_premium AS DECIMAL(18,2)) AS gross_written_premium,
    CAST(net_premium AS DECIMAL(18,2)) AS net_premium,
    CAST(commission_amt AS DECIMAL(18,2)) AS commission_amt,
    CAST(avg_premium AS DECIMAL(18,2)) AS avg_premium,
    CAST(gwp_yoy_growth_pct AS DECIMAL(9,4)) AS gwp_yoy_growth_pct,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/insights_policy/written_premium_monthly/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
