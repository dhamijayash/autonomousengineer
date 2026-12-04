UNLOAD ('SELECT accounting_period, product_line, gross_written_premium, gross_incurred, ceded_premium, ceded_claims, net_premium, net_incurred, gross_loss_ratio, net_loss_ratio, _batch_id, _load_ts FROM insights_finance.loss_ratio_monthly')
TO 's3://insdwh-migration-prod/insights_finance/loss_ratio_monthly/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
