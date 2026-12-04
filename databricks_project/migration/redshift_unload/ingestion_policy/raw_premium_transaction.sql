UNLOAD ('SELECT txn_id, policy_no, txn_type, txn_dt, effective_dt, gross_premium, tax_amt, commission_amt, currency_cd, updated_ts, _business_date, _load_ts FROM ingestion_policy.raw_premium_transaction')
TO 's3://insdwh-migration-prod/ingestion_policy/raw_premium_transaction/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
