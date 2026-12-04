UNLOAD ('SELECT policy_no, coverage_cd, coverage_desc, limit_amt, deductible_amt, annual_premium, effective_date, expiry_date, coverage_days, _batch_id, _load_ts FROM integration_policy.policy_coverage')
TO 's3://insdwh-migration-prod/integration_policy/policy_coverage/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
