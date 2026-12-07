UNLOAD ('SELECT claim_txn_id, claim_no, txn_type, txn_dt, amount, currency_cd, payee_party_id, _business_date, _load_ts FROM ingestion_claims.raw_claim_transaction')
TO 's3://insdwh-migration-prod/ingestion_claims/raw_claim_transaction/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
