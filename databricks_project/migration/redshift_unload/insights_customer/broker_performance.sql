UNLOAD ('SELECT broker_id, broker_name, region_cd, month_start, new_policies, gross_written_premium, claims_incurred, loss_ratio, rank_in_region, _batch_id, _load_ts FROM insights_customer.broker_performance')
TO 's3://insdwh-migration-prod/insights_customer/broker_performance/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
