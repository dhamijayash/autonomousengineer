UNLOAD ('SELECT product_line, accident_year, development_month, incremental_paid, cumulative_paid, _batch_id, _load_ts FROM insights_claims.claims_loss_triangle')
TO 's3://insdwh-migration-prod/insights_claims/claims_loss_triangle/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
