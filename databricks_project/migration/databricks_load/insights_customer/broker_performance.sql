CREATE OR REPLACE TABLE ins_dwh.insights_customer.broker_performance (
    broker_id STRING,
    broker_name STRING,
    region_cd STRING,
    month_start DATE,
    new_policies INT,
    gross_written_premium DECIMAL(18,2),
    claims_incurred DECIMAL(18,2),
    loss_ratio DECIMAL(9,4),
    rank_in_region INT,
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (month_start, broker_id)
COMMENT 'Insurance-Customer insights table';

COPY INTO ins_dwh.insights_customer.broker_performance
FROM (
  SELECT
    CAST(broker_id AS STRING) AS broker_id,
    CAST(broker_name AS STRING) AS broker_name,
    CAST(region_cd AS STRING) AS region_cd,
    CAST(month_start AS DATE) AS month_start,
    CAST(new_policies AS INT) AS new_policies,
    CAST(gross_written_premium AS DECIMAL(18,2)) AS gross_written_premium,
    CAST(claims_incurred AS DECIMAL(18,2)) AS claims_incurred,
    CAST(loss_ratio AS DECIMAL(9,4)) AS loss_ratio,
    CAST(rank_in_region AS INT) AS rank_in_region,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/insights_customer/broker_performance/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
