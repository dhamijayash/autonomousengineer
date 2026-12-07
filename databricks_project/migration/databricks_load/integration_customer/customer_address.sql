CREATE OR REPLACE TABLE ins_dwh.integration_customer.customer_address (
    address_id STRING,
    party_id STRING,
    address_type STRING,
    address_line STRING,
    city STRING,
    state_cd STRING,
    postcode STRING,
    country_cd STRING,
    is_primary BOOLEAN,
    effective_date DATE,
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (party_id)
COMMENT 'Insurance-Customer integration table';

COPY INTO ins_dwh.integration_customer.customer_address
FROM (
  SELECT
    CAST(address_id AS STRING) AS address_id,
    CAST(party_id AS STRING) AS party_id,
    CAST(address_type AS STRING) AS address_type,
    CAST(address_line AS STRING) AS address_line,
    CAST(city AS STRING) AS city,
    CAST(state_cd AS STRING) AS state_cd,
    CAST(postcode AS STRING) AS postcode,
    CAST(country_cd AS STRING) AS country_cd,
    CAST(is_primary AS BOOLEAN) AS is_primary,
    CAST(effective_date AS DATE) AS effective_date,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_customer/customer_address/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
