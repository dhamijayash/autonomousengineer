UNLOAD ('SELECT org_unit_id, org_unit_name, parent_org_unit_id, division, org_level, org_path, _batch_id, _load_ts FROM integration_corporate.dim_org_unit')
TO 's3://insdwh-migration-prod/integration_corporate/dim_org_unit/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
