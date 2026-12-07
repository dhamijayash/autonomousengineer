UNLOAD ('SELECT employee_id, full_name, email, org_unit_id, cost_centre_cd, job_title, grade, hire_date, termination_date, is_active, tenure_years, manager_id, salary_band, _batch_id, _load_ts FROM integration_corporate.dim_employee')
TO 's3://insdwh-migration-prod/integration_corporate/dim_employee/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
