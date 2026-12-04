UNLOAD ('SELECT journal_id, journal_line_no, account_cd, cost_centre_cd, posting_dt, period_cd, debit_amt, credit_amt, currency_cd, source_ref, description, _business_date, _load_ts FROM ingestion_finance.raw_gl_journal')
TO 's3://insdwh-migration-prod/ingestion_finance/raw_gl_journal/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
