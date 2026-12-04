UNLOAD ('SELECT breach_id, regulator, breach_type, identified_dt, reported_dt, severity, breach_status, remediation_cost, owner_employee_id, org_unit_id, _business_date, _load_ts FROM ingestion_legal_risk.raw_regulatory_breach')
TO 's3://insdwh-migration-prod/ingestion_legal_risk/raw_regulatory_breach/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
