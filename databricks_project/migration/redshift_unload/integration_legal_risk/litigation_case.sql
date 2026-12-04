UNLOAD ('SELECT case_id, claim_no, case_type, filed_date, case_status, is_open, estimated_exposure, settled_amt, days_open, defence_firm, _batch_id, _load_ts FROM integration_legal_risk.litigation_case')
TO 's3://insdwh-migration-prod/integration_legal_risk/litigation_case/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
