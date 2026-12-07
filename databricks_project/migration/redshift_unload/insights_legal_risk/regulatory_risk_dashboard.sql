UNLOAD ('SELECT as_of_date, division, high_risks, overdue_reviews, open_breaches, late_reports_ytd, remediation_cost_ytd, _batch_id, _load_ts FROM insights_legal_risk.regulatory_risk_dashboard')
TO 's3://insdwh-migration-prod/insights_legal_risk/regulatory_risk_dashboard/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
