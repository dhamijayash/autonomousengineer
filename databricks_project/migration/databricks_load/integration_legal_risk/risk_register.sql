CREATE OR REPLACE TABLE ins_dwh.integration_legal_risk.risk_register (
    risk_id STRING,
    risk_title STRING,
    risk_category STRING,
    org_unit_id STRING,
    division STRING,
    inherent_score SMALLINT,
    residual_score SMALLINT,
    risk_rating STRING,
    control_effectiveness STRING,
    owner_employee_id STRING,
    owner_name STRING,
    review_date DATE,
    is_overdue_review BOOLEAN,
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
COMMENT 'Insurance-Legal & Risk integration table';

COPY INTO ins_dwh.integration_legal_risk.risk_register
FROM (
  SELECT
    CAST(risk_id AS STRING) AS risk_id,
    CAST(risk_title AS STRING) AS risk_title,
    CAST(risk_category AS STRING) AS risk_category,
    CAST(org_unit_id AS STRING) AS org_unit_id,
    CAST(division AS STRING) AS division,
    CAST(inherent_score AS SMALLINT) AS inherent_score,
    CAST(residual_score AS SMALLINT) AS residual_score,
    CAST(risk_rating AS STRING) AS risk_rating,
    CAST(control_effectiveness AS STRING) AS control_effectiveness,
    CAST(owner_employee_id AS STRING) AS owner_employee_id,
    CAST(owner_name AS STRING) AS owner_name,
    CAST(review_date AS DATE) AS review_date,
    CAST(is_overdue_review AS BOOLEAN) AS is_overdue_review,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_legal_risk/risk_register/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
