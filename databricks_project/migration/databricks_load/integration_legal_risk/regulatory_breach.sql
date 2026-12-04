CREATE OR REPLACE TABLE ins_dwh.integration_legal_risk.regulatory_breach (
    breach_id STRING,
    regulator STRING,
    breach_type STRING,
    identified_date DATE,
    reported_date DATE,
    days_to_report INT,
    is_late_report BOOLEAN,
    severity STRING,
    breach_status STRING,
    is_open BOOLEAN,
    remediation_cost DECIMAL(18,2),
    division STRING,
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
COMMENT 'Insurance-Legal & Risk integration table';

COPY INTO ins_dwh.integration_legal_risk.regulatory_breach
FROM (
  SELECT
    CAST(breach_id AS STRING) AS breach_id,
    CAST(regulator AS STRING) AS regulator,
    CAST(breach_type AS STRING) AS breach_type,
    CAST(identified_date AS DATE) AS identified_date,
    CAST(reported_date AS DATE) AS reported_date,
    CAST(days_to_report AS INT) AS days_to_report,
    CAST(is_late_report AS BOOLEAN) AS is_late_report,
    CAST(severity AS STRING) AS severity,
    CAST(breach_status AS STRING) AS breach_status,
    CAST(is_open AS BOOLEAN) AS is_open,
    CAST(remediation_cost AS DECIMAL(18,2)) AS remediation_cost,
    CAST(division AS STRING) AS division,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_legal_risk/regulatory_breach/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
