UNLOAD ('SELECT currency_cd, rate_dt, rate_to_aud, _business_date, _load_ts FROM ingestion_finance.raw_fx_rate')
TO 's3://insdwh-migration-prod/ingestion_finance/raw_fx_rate/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
