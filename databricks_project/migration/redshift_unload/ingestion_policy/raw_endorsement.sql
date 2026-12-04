UNLOAD ('SELECT endorsement_id, policy_no, endorsement_type, endorsement_dt, premium_delta, JSON_SERIALIZE(payload) AS payload, _business_date, _load_ts FROM ingestion_policy.raw_endorsement')
TO 's3://insdwh-migration-prod/ingestion_policy/raw_endorsement/'
IAM_ROLE 'arn:aws:iam::000000000000:role/insdwh-redshift-s3'
FORMAT AS PARQUET
ALLOWOVERWRITE
MAXFILESIZE 512 MB;
