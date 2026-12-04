CREATE OR REPLACE TABLE ins_dwh.ingestion_finance.raw_gl_journal (
    journal_id STRING,
    journal_line_no INT,
    account_cd STRING,
    cost_centre_cd STRING,
    posting_dt DATE,
    period_cd STRING,
    debit_amt DECIMAL(18,2),
    credit_amt DECIMAL(18,2),
    currency_cd STRING,
    source_ref STRING,
    description STRING,
    _business_date DATE,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (posting_dt, account_cd)
COMMENT 'Raw Oracle EBS General Ledger extract (CSV)';

COPY INTO ins_dwh.ingestion_finance.raw_gl_journal
FROM (
  SELECT
    CAST(journal_id AS STRING) AS journal_id,
    CAST(journal_line_no AS INT) AS journal_line_no,
    CAST(account_cd AS STRING) AS account_cd,
    CAST(cost_centre_cd AS STRING) AS cost_centre_cd,
    CAST(posting_dt AS DATE) AS posting_dt,
    CAST(period_cd AS STRING) AS period_cd,
    CAST(debit_amt AS DECIMAL(18,2)) AS debit_amt,
    CAST(credit_amt AS DECIMAL(18,2)) AS credit_amt,
    CAST(currency_cd AS STRING) AS currency_cd,
    CAST(source_ref AS STRING) AS source_ref,
    CAST(description AS STRING) AS description,
    CAST(_business_date AS DATE) AS _business_date,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/ingestion_finance/raw_gl_journal/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
