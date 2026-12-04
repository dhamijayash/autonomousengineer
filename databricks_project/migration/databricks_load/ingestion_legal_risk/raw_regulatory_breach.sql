CREATE OR REPLACE TABLE ins_dwh.ingestion_legal_risk.raw_regulatory_breach (
    breach_id STRING,
    regulator STRING,
    breach_type STRING,
    identified_dt DATE,
    reported_dt DATE,
    severity STRING,
    breach_status STRING,
    remediation_cost DECIMAL(18,2),
    owner_employee_id STRING,
    org_unit_id STRING,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
COMMENT 'Raw GRC Platform (ServiceNow IRM) extract (CSV)';

COPY INTO ins_dwh.ingestion_legal_risk.raw_regulatory_breach
FROM (
  SELECT
    CAST(breach_id AS STRING) AS breach_id,
    CAST(regulator AS STRING) AS regulator,
    CAST(breach_type AS STRING) AS breach_type,
    CAST(identified_dt AS DATE) AS identified_dt,
    CAST(reported_dt AS DATE) AS reported_dt,
    CAST(severity AS STRING) AS severity,
    CAST(breach_status AS STRING) AS breach_status,
    CAST(remediation_cost AS DECIMAL(18,2)) AS remediation_cost,
    CAST(owner_employee_id AS STRING) AS owner_employee_id,
    CAST(org_unit_id AS STRING) AS org_unit_id,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_legal_risk/raw_regulatory_breach/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
