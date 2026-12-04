UNLOAD ('SELECT party_id, channel, consent_flag, consent_ts, JSON_SERIALIZE(attributes) AS attributes, _business_date, _load_ts FROM ingestion_customer.raw_party_consent')
TO 's3://insdwh-migration-prod/ingestion_customer/raw_party_consent/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
