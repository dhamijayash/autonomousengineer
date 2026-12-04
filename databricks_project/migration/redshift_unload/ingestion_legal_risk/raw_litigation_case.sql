UNLOAD ('SELECT case_id, claim_no, court_name, case_type, filed_dt, case_status, plaintiff_counsel, defence_firm, estimated_exposure, settled_amt, closed_dt, _business_date, _load_ts FROM ingestion_legal_risk.raw_litigation_case')
TO 's3://insdwh-migration-prod/ingestion_legal_risk/raw_litigation_case/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
