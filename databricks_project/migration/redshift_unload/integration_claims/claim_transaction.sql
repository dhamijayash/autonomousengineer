UNLOAD ('SELECT claim_txn_id, claim_no, txn_type, txn_date, accounting_period, paid_amt, reserve_movement_amt, recovery_amt, currency_cd, _batch_id, _load_ts FROM integration_claims.claim_transaction')
TO 's3://insdwh-migration-prod/integration_claims/claim_transaction/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
