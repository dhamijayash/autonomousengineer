CREATE OR REPLACE TABLE ins_dwh.ingestion_legal_risk.raw_fraud_alert (
    alert_id STRING,
    claim_no STRING,
    rule_cd STRING,
    score DECIMAL(9,4),
    alert_ts TIMESTAMP,
    disposition STRING,
    investigator_id STRING,
    details STRING,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (alert_ts, claim_no)
COMMENT 'Raw SAS Fraud Framework extract (JSON)';

COPY INTO ins_dwh.ingestion_legal_risk.raw_fraud_alert
FROM (
  SELECT
    CAST(alert_id AS STRING) AS alert_id,
    CAST(claim_no AS STRING) AS claim_no,
    CAST(rule_cd AS STRING) AS rule_cd,
    CAST(score AS DECIMAL(9,4)) AS score,
    CAST(alert_ts AS TIMESTAMP) AS alert_ts,
    CAST(disposition AS STRING) AS disposition,
    CAST(investigator_id AS STRING) AS investigator_id,
    CAST(details AS STRING) AS details,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_legal_risk/raw_fraud_alert/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
