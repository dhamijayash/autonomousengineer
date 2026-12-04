UNLOAD ('SELECT alert_id, claim_no, rule_cd, fraud_score, score_band, alert_ts, disposition, is_confirmed_fraud, investigator_id, detection_channel, _batch_id, _load_ts FROM integration_legal_risk.fraud_alert')
TO 's3://insdwh-migration-prod/integration_legal_risk/fraud_alert/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
