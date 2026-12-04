CREATE OR REPLACE TABLE ins_dwh.insights_legal_risk.regulatory_risk_dashboard (
    as_of_date DATE,
    division STRING,
    high_risks INT,
    overdue_reviews INT,
    open_breaches INT,
    late_reports_ytd INT,
    remediation_cost_ytd DECIMAL(18,2),
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
PARTITIONED BY (as_of_date)
COMMENT 'Insurance-Legal & Risk insights table';

COPY INTO ins_dwh.insights_legal_risk.regulatory_risk_dashboard
FROM (
  SELECT
    CAST(as_of_date AS DATE) AS as_of_date,
    CAST(division AS STRING) AS division,
    CAST(high_risks AS INT) AS high_risks,
    CAST(overdue_reviews AS INT) AS overdue_reviews,
    CAST(open_breaches AS INT) AS open_breaches,
    CAST(late_reports_ytd AS INT) AS late_reports_ytd,
    CAST(remediation_cost_ytd AS DECIMAL(18,2)) AS remediation_cost_ytd,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/insights_legal_risk/regulatory_risk_dashboard/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
