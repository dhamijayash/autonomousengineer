UNLOAD ('SELECT accounting_period, cost_centre_cd, cost_centre_name, division, actual_expense, monthly_budget, variance_amt, variance_pct, _batch_id, _load_ts FROM insights_corporate.expense_by_cost_centre')
TO 's3://insdwh-migration-prod/insights_corporate/expense_by_cost_centre/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
