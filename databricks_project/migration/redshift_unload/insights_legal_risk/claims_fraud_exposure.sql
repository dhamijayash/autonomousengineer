UNLOAD ('SELECT month_start, product_line, loss_cause, claims_reported, alerts_raised, confirmed_fraud, fraud_rate_pct, confirmed_fraud_incurred, litigated_claims, litigation_exposure, _batch_id, _load_ts FROM insights_legal_risk.claims_fraud_exposure')
TO 's3://insdwh-migration-prod/insights_legal_risk/claims_fraud_exposure/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
