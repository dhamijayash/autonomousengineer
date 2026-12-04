CREATE OR REPLACE TABLE ins_dwh.integration_finance.gl_journal_line (
    journal_id STRING,
    journal_line_no INT,
    account_cd STRING,
    account_type STRING,
    cost_centre_cd STRING,
    posting_date DATE,
    accounting_period STRING,
    amount_local DECIMAL(18,2),
    currency_cd STRING,
    fx_rate DECIMAL(18,8),
    amount_aud DECIMAL(18,2),
    source_ref STRING,
    _batch_id BIGINT,
    _load_ts TIMESTAMP
)
USING DELTA
CLUSTER BY (posting_date, account_cd)
COMMENT 'Insurance-Finance integration table';

COPY INTO ins_dwh.integration_finance.gl_journal_line
FROM (
  SELECT
    CAST(journal_id AS STRING) AS journal_id,
    CAST(journal_line_no AS INT) AS journal_line_no,
    CAST(account_cd AS STRING) AS account_cd,
    CAST(account_type AS STRING) AS account_type,
    CAST(cost_centre_cd AS STRING) AS cost_centre_cd,
    CAST(posting_date AS DATE) AS posting_date,
    CAST(accounting_period AS STRING) AS accounting_period,
    CAST(amount_local AS DECIMAL(18,2)) AS amount_local,
    CAST(currency_cd AS STRING) AS currency_cd,
    CAST(fx_rate AS DECIMAL(18,8)) AS fx_rate,
    CAST(amount_aud AS DECIMAL(18,2)) AS amount_aud,
    CAST(source_ref AS STRING) AS source_ref,
    CAST(_batch_id AS BIGINT) AS _batch_id,
    CAST(_load_ts AS TIMESTAMP) AS _load_ts
  FROM 's3://insdwh-migration-prod/integration_finance/gl_journal_line/'
)
FILEFORMAT = PARQUET
COPY_OPTIONS ('force' = 'true');
