CREATE OR REPLACE TABLE ins_dwh.ingestion_legal_risk.raw_litigation_case (
    case_id STRING,
    claim_no STRING,
    court_name STRING,
    case_type STRING,
    filed_dt DATE,
    case_status STRING,
    plaintiff_counsel STRING,
    defence_firm STRING,
    estimated_exposure DECIMAL(18,2),
    settled_amt DECIMAL(18,2),
    closed_dt DATE,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (filed_dt, claim_no)
COMMENT 'Raw Legal Case Management (Mitratech) extract (CSV)';

COPY INTO ins_dwh.ingestion_legal_risk.raw_litigation_case
FROM (
  SELECT
    CAST(case_id AS STRING) AS case_id,
    CAST(claim_no AS STRING) AS claim_no,
    CAST(court_name AS STRING) AS court_name,
    CAST(case_type AS STRING) AS case_type,
    CAST(filed_dt AS DATE) AS filed_dt,
    CAST(case_status AS STRING) AS case_status,
    CAST(plaintiff_counsel AS STRING) AS plaintiff_counsel,
    CAST(defence_firm AS STRING) AS defence_firm,
    CAST(estimated_exposure AS DECIMAL(18,2)) AS estimated_exposure,
    CAST(settled_amt AS DECIMAL(18,2)) AS settled_amt,
    CAST(closed_dt AS DATE) AS closed_dt,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_legal_risk/raw_litigation_case/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
