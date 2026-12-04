UNLOAD ('SELECT cat_cd, cat_name, event_start_dt, event_end_dt, region, _business_date, _load_ts FROM ingestion_claims.raw_catastrophe_event')
TO 's3://insdwh-migration-prod/ingestion_claims/raw_catastrophe_event/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
