UNLOAD ('SELECT risk_id, risk_title, risk_category, org_unit_id, inherent_likelihood, inherent_impact, residual_likelihood, residual_impact, control_effectiveness, owner_employee_id, review_dt, _business_date, _load_ts FROM ingestion_legal_risk.raw_risk_register')
TO 's3://insdwh-migration-prod/ingestion_legal_risk/raw_risk_register/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
