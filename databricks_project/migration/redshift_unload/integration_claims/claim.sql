UNLOAD ('SELECT claim_no, policy_no, loss_date, reported_date, report_lag_days, claim_status, loss_cause, loss_state_cd, claimant_party_id, adjuster_id, catastrophe_cd, catastrophe_name, is_catastrophe, total_paid, total_reserve, total_recovery, total_incurred, is_open, source_updated_ts, _batch_id, _load_ts FROM integration_claims.claim')
TO 's3://insdwh-migration-prod/integration_claims/claim/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
