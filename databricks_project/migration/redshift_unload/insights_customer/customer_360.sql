UNLOAD ('SELECT party_id, full_name, age_band, primary_state_cd, active_policy_count, total_written_premium, open_claim_count, total_claims_incurred, lifetime_loss_ratio, tenure_years, customer_segment, as_of_date, _batch_id, _load_ts FROM insights_customer.customer_360')
TO 's3://insdwh-migration-prod/insights_customer/customer_360/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
