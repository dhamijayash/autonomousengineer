UNLOAD ('SELECT breach_id, regulator, breach_type, identified_date, reported_date, days_to_report, is_late_report, severity, breach_status, is_open, remediation_cost, division, _batch_id, _load_ts FROM integration_legal_risk.regulatory_breach')
TO 's3://insdwh-migration-prod/integration_legal_risk/regulatory_breach/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
