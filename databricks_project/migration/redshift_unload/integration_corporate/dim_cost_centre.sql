UNLOAD ('SELECT cost_centre_cd, cost_centre_name, org_unit_id, division, annual_budget, monthly_budget, _batch_id, _load_ts FROM integration_corporate.dim_cost_centre')
TO 's3://insdwh-migration-prod/integration_corporate/dim_cost_centre/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
