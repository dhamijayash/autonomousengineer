CREATE OR REPLACE TABLE ins_dwh.integration_legal_risk.fraud_alert (
    alert_id STRING NOT NULL,
    claim_no STRING,
    rule_cd STRING,
    fraud_score DECIMAL(9,4),
    score_band STRING,
    alert_ts TIMESTAMP,
    disposition STRING,
    is_confirmed_fraud BOOLEAN,
    investigator_id STRING,
    detection_channel STRING,
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (alert_ts, claim_no)
COMMENT 'Insurance-Legal & Risk integration table';

COPY INTO ins_dwh.integration_legal_risk.fraud_alert
FROM (
  SELECT
    CAST(alert_id AS STRING) AS alert_id,
    CAST(claim_no AS STRING) AS claim_no,
    CAST(rule_cd AS STRING) AS rule_cd,
    CAST(fraud_score AS DECIMAL(9,4)) AS fraud_score,
    CAST(score_band AS STRING) AS score_band,
    CAST(alert_ts AS TIMESTAMP) AS alert_ts,
    CAST(disposition AS STRING) AS disposition,
    CAST(is_confirmed_fraud AS BOOLEAN) AS is_confirmed_fraud,
    CAST(investigator_id AS STRING) AS investigator_id,
    CAST(detection_channel AS STRING) AS detection_channel,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_legal_risk/fraud_alert/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
