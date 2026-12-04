CREATE OR REPLACE TABLE ins_dwh.ingestion_customer.raw_party_consent (
    party_id STRING,
    channel STRING,
    consent_flag STRING,
    consent_ts TIMESTAMP,
    attributes STRING,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (consent_ts, party_id)
COMMENT 'Raw Marketing Consent Hub extract (JSON)';

COPY INTO ins_dwh.ingestion_customer.raw_party_consent
FROM (
  SELECT
    CAST(party_id AS STRING) AS party_id,
    CAST(channel AS STRING) AS channel,
    CAST(consent_flag AS STRING) AS consent_flag,
    CAST(consent_ts AS TIMESTAMP) AS consent_ts,
    CAST(attributes AS STRING) AS attributes,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_customer/raw_party_consent/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
