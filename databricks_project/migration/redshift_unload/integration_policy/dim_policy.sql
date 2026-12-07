UNLOAD ('SELECT policy_sk, policy_no, product_cd, product_line, party_id, broker_id, inception_date, expiry_date, policy_status, sum_insured, currency_cd, channel, state_cd, policy_term_months, endorsement_count, row_hash, effective_from, effective_to, is_current, _batch_id, _load_ts FROM integration_policy.dim_policy')
TO 's3://insdwh-migration-prod/integration_policy/dim_policy/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
