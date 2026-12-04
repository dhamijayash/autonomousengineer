UNLOAD ('SELECT snapshot_date, product_line, state_cd, inforce_count, total_sum_insured, avg_term_months, _batch_id, _load_ts FROM insights_policy.policy_inforce_snapshot')
TO 's3://insdwh-migration-prod/insights_policy/policy_inforce_snapshot/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
