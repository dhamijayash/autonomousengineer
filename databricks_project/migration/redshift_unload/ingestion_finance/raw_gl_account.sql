UNLOAD ('SELECT account_cd, account_name, account_type, parent_account_cd, is_active, _business_date, _load_ts FROM ingestion_finance.raw_gl_account')
TO 's3://insdwh-migration-prod/ingestion_finance/raw_gl_account/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
