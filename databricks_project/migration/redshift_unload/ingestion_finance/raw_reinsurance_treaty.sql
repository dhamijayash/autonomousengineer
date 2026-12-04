UNLOAD ('SELECT treaty_id, treaty_type, reinsurer_name, product_cd, cession_pct, retention_amt, limit_amt, start_dt, end_dt, _business_date, _load_ts FROM ingestion_finance.raw_reinsurance_treaty')
TO 's3://insdwh-migration-prod/ingestion_finance/raw_reinsurance_treaty/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
