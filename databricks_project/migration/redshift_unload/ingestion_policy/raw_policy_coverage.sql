UNLOAD ('SELECT policy_no, coverage_cd, coverage_desc, limit_amt, deductible_amt, premium_amt, effective_dt, expiry_dt, _business_date, _load_ts FROM ingestion_policy.raw_policy_coverage')
TO 's3://insdwh-migration-prod/ingestion_policy/raw_policy_coverage/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
