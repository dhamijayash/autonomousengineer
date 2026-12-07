UNLOAD ('SELECT treaty_id, treaty_type, reinsurer_name, product_line, accounting_period, ceded_premium, ceded_claims, _batch_id, _load_ts FROM integration_finance.reinsurance_cession')
TO 's3://insdwh-migration-prod/integration_finance/reinsurance_cession/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
