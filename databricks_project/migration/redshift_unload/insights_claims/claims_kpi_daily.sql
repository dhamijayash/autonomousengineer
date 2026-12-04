UNLOAD ('SELECT kpi_date, product_line, loss_state_cd, new_claims, closed_claims, open_claims, paid_amt, incurred_amt, avg_report_lag_days, cat_claim_pct, _batch_id, _load_ts FROM insights_claims.claims_kpi_daily')
TO 's3://insdwh-migration-prod/insights_claims/claims_kpi_daily/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
