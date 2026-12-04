UNLOAD ('SELECT employee_id, first_name, last_name, email, org_unit_id, cost_centre_cd, job_title, grade, hire_dt, termination_dt, manager_id, annual_salary, employment_type, _business_date, _load_ts FROM ingestion_corporate.raw_employee')
TO 's3://insdwh-migration-prod/ingestion_corporate/raw_employee/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
