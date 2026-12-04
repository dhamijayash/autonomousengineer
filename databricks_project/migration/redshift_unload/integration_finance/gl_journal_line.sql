UNLOAD ('SELECT journal_id, journal_line_no, account_cd, account_type, cost_centre_cd, posting_date, accounting_period, amount_local, currency_cd, fx_rate, amount_aud, source_ref, _batch_id, _load_ts FROM integration_finance.gl_journal_line')
TO 's3://insdwh-migration-prod/integration_finance/gl_journal_line/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
