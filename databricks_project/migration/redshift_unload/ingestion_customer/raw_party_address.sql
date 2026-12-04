UNLOAD ('SELECT address_id, party_id, address_type, line1, line2, city, state_cd, postcode, country_cd, is_primary, effective_dt, _business_date, _load_ts FROM ingestion_customer.raw_party_address')
TO 's3://insdwh-migration-prod/ingestion_customer/raw_party_address/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
