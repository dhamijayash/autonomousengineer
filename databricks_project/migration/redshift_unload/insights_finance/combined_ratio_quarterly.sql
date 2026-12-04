UNLOAD ('SELECT fiscal_quarter, product_line, net_premium, net_incurred, allocated_expenses, loss_ratio, expense_ratio, combined_ratio, _batch_id, _load_ts FROM insights_finance.combined_ratio_quarterly')
TO 's3://insdwh-migration-prod/insights_finance/combined_ratio_quarterly/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
