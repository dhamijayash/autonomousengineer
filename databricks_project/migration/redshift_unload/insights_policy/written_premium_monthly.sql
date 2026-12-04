UNLOAD ('SELECT accounting_period, product_line, state_cd, channel, policy_count, gross_written_premium, net_premium, commission_amt, avg_premium, gwp_yoy_growth_pct, _batch_id, _load_ts FROM insights_policy.written_premium_monthly')
TO 's3://insdwh-migration-prod/insights_policy/written_premium_monthly/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
