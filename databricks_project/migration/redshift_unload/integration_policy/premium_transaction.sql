UNLOAD ('SELECT txn_id, policy_no, txn_type, txn_date, effective_date, accounting_period, gross_written_premium, tax_amt, commission_amt, net_premium, currency_cd, source_updated_ts, _batch_id, _load_ts FROM integration_policy.premium_transaction')
TO 's3://insdwh-migration-prod/integration_policy/premium_transaction/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
