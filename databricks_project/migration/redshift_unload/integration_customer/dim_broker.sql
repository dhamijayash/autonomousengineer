UNLOAD ('SELECT broker_id, broker_name, licence_no, agency_cd, region_cd, commission_tier, is_active, onboard_date, _batch_id, _load_ts FROM integration_customer.dim_broker')
TO 's3://insdwh-migration-prod/integration_customer/dim_broker/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
