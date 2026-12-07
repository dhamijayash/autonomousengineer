UNLOAD ('SELECT party_id, party_type, first_name, last_name, org_name, date_of_birth, gender, tax_id, email, phone, status_cd, created_dt, updated_dt, _business_date, _load_ts FROM ingestion_customer.raw_party')
TO 's3://insdwh-migration-prod/ingestion_customer/raw_party/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
