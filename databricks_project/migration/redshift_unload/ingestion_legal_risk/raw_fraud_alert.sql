UNLOAD ('SELECT alert_id, claim_no, rule_cd, score, alert_ts, disposition, investigator_id, JSON_SERIALIZE(details) AS details, _business_date, _load_ts FROM ingestion_legal_risk.raw_fraud_alert')
TO 's3://insdwh-migration-prod/ingestion_legal_risk/raw_fraud_alert/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
