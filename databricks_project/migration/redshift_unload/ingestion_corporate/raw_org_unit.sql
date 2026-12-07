UNLOAD ('SELECT org_unit_id, org_unit_name, parent_org_unit_id, division, head_employee_id, _business_date, _load_ts FROM ingestion_corporate.raw_org_unit')
TO 's3://insdwh-migration-prod/ingestion_corporate/raw_org_unit/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
