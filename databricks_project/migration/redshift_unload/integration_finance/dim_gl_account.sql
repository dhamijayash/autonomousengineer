UNLOAD ('SELECT account_cd, account_name, account_type, parent_account_cd, account_level, account_path, is_active, _batch_id, _load_ts FROM integration_finance.dim_gl_account')
TO 's3://insdwh-migration-prod/integration_finance/dim_gl_account/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
