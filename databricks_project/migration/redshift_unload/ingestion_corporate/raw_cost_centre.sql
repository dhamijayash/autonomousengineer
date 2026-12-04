UNLOAD ('SELECT cost_centre_cd, cost_centre_name, org_unit_id, budget_owner_id, annual_budget, _business_date, _load_ts FROM ingestion_corporate.raw_cost_centre')
TO 's3://insdwh-migration-prod/ingestion_corporate/raw_cost_centre/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
