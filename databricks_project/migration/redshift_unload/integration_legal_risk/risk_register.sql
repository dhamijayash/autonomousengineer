UNLOAD ('SELECT risk_id, risk_title, risk_category, org_unit_id, division, inherent_score, residual_score, risk_rating, control_effectiveness, owner_employee_id, owner_name, review_date, is_overdue_review, _batch_id, _load_ts FROM integration_legal_risk.risk_register')
TO 's3://insdwh-migration-prod/integration_legal_risk/risk_register/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
