CREATE OR REPLACE TABLE ins_dwh.integration_legal_risk.litigation_case (
    case_id STRING,
    claim_no STRING,
    case_type STRING,
    filed_date DATE,
    case_status STRING,
    is_open BOOLEAN,
    estimated_exposure DECIMAL(18,2),
    settled_amt DECIMAL(18,2),
    days_open INT,
    defence_firm STRING,
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (filed_date, claim_no)
COMMENT 'Insurance-Legal & Risk integration table';

COPY INTO ins_dwh.integration_legal_risk.litigation_case
FROM (
  SELECT
    CAST(case_id AS STRING) AS case_id,
    CAST(claim_no AS STRING) AS claim_no,
    CAST(case_type AS STRING) AS case_type,
    CAST(filed_date AS DATE) AS filed_date,
    CAST(case_status AS STRING) AS case_status,
    CAST(is_open AS BOOLEAN) AS is_open,
    CAST(estimated_exposure AS DECIMAL(18,2)) AS estimated_exposure,
    CAST(settled_amt AS DECIMAL(18,2)) AS settled_amt,
    CAST(days_open AS INT) AS days_open,
    CAST(defence_firm AS STRING) AS defence_firm,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_legal_risk/litigation_case/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
