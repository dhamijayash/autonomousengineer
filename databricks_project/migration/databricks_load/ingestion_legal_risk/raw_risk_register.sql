CREATE OR REPLACE TABLE ins_dwh.ingestion_legal_risk.raw_risk_register (
    risk_id STRING,
    risk_title STRING,
    risk_category STRING,
    org_unit_id STRING,
    inherent_likelihood SMALLINT,
    inherent_impact SMALLINT,
    residual_likelihood SMALLINT,
    residual_impact SMALLINT,
    control_effectiveness STRING,
    owner_employee_id STRING,
    review_dt DATE,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
COMMENT 'Raw GRC Platform (ServiceNow IRM) extract (PARQUET)';

COPY INTO ins_dwh.ingestion_legal_risk.raw_risk_register
FROM (
  SELECT
    CAST(risk_id AS STRING) AS risk_id,
    CAST(risk_title AS STRING) AS risk_title,
    CAST(risk_category AS STRING) AS risk_category,
    CAST(org_unit_id AS STRING) AS org_unit_id,
    CAST(inherent_likelihood AS SMALLINT) AS inherent_likelihood,
    CAST(inherent_impact AS SMALLINT) AS inherent_impact,
    CAST(residual_likelihood AS SMALLINT) AS residual_likelihood,
    CAST(residual_impact AS SMALLINT) AS residual_impact,
    CAST(control_effectiveness AS STRING) AS control_effectiveness,
    CAST(owner_employee_id AS STRING) AS owner_employee_id,
    CAST(review_dt AS DATE) AS review_dt,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_legal_risk/raw_risk_register/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
