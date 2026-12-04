UNLOAD ('SELECT broker_id, broker_name, licence_no, agency_cd, region_cd, commission_tier, active_flag, onboard_dt, _business_date, _load_ts FROM ingestion_customer.raw_broker')
TO 's3://insdwh-migration-prod/ingestion_customer/raw_broker/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
