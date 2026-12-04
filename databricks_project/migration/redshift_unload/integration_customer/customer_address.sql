UNLOAD ('SELECT address_id, party_id, address_type, address_line, city, state_cd, postcode, country_cd, is_primary, effective_date, _batch_id, _load_ts FROM integration_customer.customer_address')
TO 's3://insdwh-migration-prod/integration_customer/customer_address/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
