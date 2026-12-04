UNLOAD ('SELECT snapshot_date, division, org_unit_name, active_headcount, new_hires_ytd, leavers_ytd, attrition_rate_pct, avg_tenure_years, _batch_id, _load_ts FROM insights_corporate.headcount_by_unit')
TO 's3://insdwh-migration-prod/insights_corporate/headcount_by_unit/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
