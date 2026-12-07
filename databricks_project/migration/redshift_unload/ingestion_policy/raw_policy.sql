UNLOAD ('SELECT policy_no, product_cd, party_id, broker_id, inception_dt, expiry_dt, status_cd, sum_insured, currency_cd, channel_cd, state_cd, source_system, updated_ts, _business_date, _load_ts FROM ingestion_policy.raw_policy')
TO 's3://insdwh-migration-prod/ingestion_policy/raw_policy/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
