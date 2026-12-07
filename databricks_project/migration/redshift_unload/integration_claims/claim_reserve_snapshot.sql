UNLOAD ('SELECT claim_no, valuation_date, indemnity_reserve, expense_reserve, total_reserve, _batch_id, _load_ts FROM integration_claims.claim_reserve_snapshot')
TO 's3://insdwh-migration-prod/integration_claims/claim_reserve_snapshot/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
