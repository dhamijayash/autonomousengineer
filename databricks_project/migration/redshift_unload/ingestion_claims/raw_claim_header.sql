UNLOAD ('SELECT claim_no, policy_no, loss_dt, reported_dt, claim_status, loss_cause_cd, loss_state_cd, claimant_party_id, adjuster_id, catastrophe_cd, description, updated_ts, _business_date, _load_ts FROM ingestion_claims.raw_claim_header')
TO 's3://insdwh-migration-prod/ingestion_claims/raw_claim_header/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
