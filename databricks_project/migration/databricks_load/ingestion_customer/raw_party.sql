CREATE OR REPLACE TABLE ins_dwh.ingestion_customer.raw_party (
    party_id STRING,
    party_type STRING,
    first_name STRING,
    last_name STRING,
    org_name STRING,
    date_of_birth STRING,
    gender STRING,
    tax_id STRING,
    email STRING,
    phone STRING,
    status_cd STRING,
    created_dt STRING,
    updated_dt STRING,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (updated_dt, party_id)
COMMENT 'Raw Salesforce CRM extract (CSV)';

COPY INTO ins_dwh.ingestion_customer.raw_party
FROM (
  SELECT
    CAST(party_id AS STRING) AS party_id,
    CAST(party_type AS STRING) AS party_type,
    CAST(first_name AS STRING) AS first_name,
    CAST(last_name AS STRING) AS last_name,
    CAST(org_name AS STRING) AS org_name,
    CAST(date_of_birth AS STRING) AS date_of_birth,
    CAST(gender AS STRING) AS gender,
    CAST(tax_id AS STRING) AS tax_id,
    CAST(email AS STRING) AS email,
    CAST(phone AS STRING) AS phone,
    CAST(status_cd AS STRING) AS status_cd,
    CAST(created_dt AS STRING) AS created_dt,
    CAST(updated_dt AS STRING) AS updated_dt,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_customer/raw_party/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
