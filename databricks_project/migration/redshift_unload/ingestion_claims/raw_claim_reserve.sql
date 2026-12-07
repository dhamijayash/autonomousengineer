UNLOAD ('SELECT claim_no, reserve_type, reserve_amt, valuation_dt, _business_date, _load_ts FROM ingestion_claims.raw_claim_reserve')
TO 's3://insdwh-migration-prod/ingestion_claims/raw_claim_reserve/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
