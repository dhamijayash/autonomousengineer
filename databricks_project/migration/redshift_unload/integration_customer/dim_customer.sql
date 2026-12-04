UNLOAD ('SELECT customer_sk, party_id, party_type, full_name, date_of_birth, age_band, gender, email, phone, primary_state_cd, primary_postcode, marketing_consent, customer_status, row_hash, effective_from, effective_to, is_current, _batch_id, _load_ts FROM integration_customer.dim_customer')
TO 's3://insdwh-migration-prod/integration_customer/dim_customer/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
