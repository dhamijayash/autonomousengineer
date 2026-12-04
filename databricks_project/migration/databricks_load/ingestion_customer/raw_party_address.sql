CREATE OR REPLACE TABLE ins_dwh.ingestion_customer.raw_party_address (
    address_id STRING,
    party_id STRING,
    address_type STRING,
    line1 STRING,
    line2 STRING,
    city STRING,
    state_cd STRING,
    postcode STRING,
    country_cd STRING,
    is_primary STRING,
    effective_dt STRING,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (party_id)
COMMENT 'Raw Salesforce CRM extract (CSV)';

COPY INTO ins_dwh.ingestion_customer.raw_party_address
FROM (
  SELECT
    CAST(address_id AS STRING) AS address_id,
    CAST(party_id AS STRING) AS party_id,
    CAST(address_type AS STRING) AS address_type,
    CAST(line1 AS STRING) AS line1,
    CAST(line2 AS STRING) AS line2,
    CAST(city AS STRING) AS city,
    CAST(state_cd AS STRING) AS state_cd,
    CAST(postcode AS STRING) AS postcode,
    CAST(country_cd AS STRING) AS country_cd,
    CAST(is_primary AS STRING) AS is_primary,
    CAST(effective_dt AS STRING) AS effective_dt,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_customer/raw_party_address/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
