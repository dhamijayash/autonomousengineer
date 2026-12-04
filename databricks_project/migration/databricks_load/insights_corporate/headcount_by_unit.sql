CREATE OR REPLACE TABLE ins_dwh.insights_corporate.headcount_by_unit (
    snapshot_date DATE,
    division STRING,
    org_unit_name STRING,
    active_headcount INT,
    new_hires_ytd INT,
    leavers_ytd INT,
    attrition_rate_pct DECIMAL(9,4),
    avg_tenure_years DECIMAL(9,2),
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
PARTITIONED BY (snapshot_date)
COMMENT 'Insurance-Corporate insights table';

COPY INTO ins_dwh.insights_corporate.headcount_by_unit
FROM (
  SELECT
    CAST(snapshot_date AS DATE) AS snapshot_date,
    CAST(division AS STRING) AS division,
    CAST(org_unit_name AS STRING) AS org_unit_name,
    CAST(active_headcount AS INT) AS active_headcount,
    CAST(new_hires_ytd AS INT) AS new_hires_ytd,
    CAST(leavers_ytd AS INT) AS leavers_ytd,
    CAST(attrition_rate_pct AS DECIMAL(9,4)) AS attrition_rate_pct,
    CAST(avg_tenure_years AS DECIMAL(9,2)) AS avg_tenure_years,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/insights_corporate/headcount_by_unit/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
