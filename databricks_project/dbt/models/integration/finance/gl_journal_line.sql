-- Migrated from Redshift integration_finance.gl_journal_line (view integration_finance.v_gl_journal_line, procedure integration_finance.sp_load_gl_journal_line; load: procedure)
{{ config(
    materialized='incremental',
    incremental_strategy='replace_where',
    incremental_predicates=["accounting_period IN ((DATE_FORMAT(DATE_ADD(MONTH, -1, " ~ business_date() ~ "), 'yyyyMM')), (DATE_FORMAT(" ~ business_date() ~ ", 'yyyyMM')))"],
    liquid_clustered_by=['posting_date', 'account_cd']
) }}

SELECT
    journal_id,
    journal_line_no,
    account_cd,
    account_type,
    cost_centre_cd,
    posting_date,
    accounting_period,
    amount_local,
    currency_cd,
    fx_rate,
    amount_aud,
    source_ref,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
WITH fx AS (
  SELECT
    r.currency_cd,
    r.rate_dt,
    r.rate_to_aud,
    LEAD(r.rate_dt) OVER (PARTITION BY r.currency_cd ORDER BY r.rate_dt NULLS LAST) AS next_rate_dt
  FROM (
    SELECT DISTINCT
      currency_cd,
      rate_dt,
      rate_to_aud
    FROM {{ source('ingestion_finance', 'raw_fx_rate') }}
  ) AS r
), jl AS (
  SELECT
    j.*,
    ROW_NUMBER() OVER (PARTITION BY j.journal_id, j.journal_line_no ORDER BY j._load_ts DESC NULLS FIRST) AS rn
  FROM {{ source('ingestion_finance', 'raw_gl_journal') }} AS j
)
SELECT
  jl.journal_id,
  jl.journal_line_no,
  jl.account_cd,
  COALESCE(a.account_type, 'UNMAPPED') AS account_type,
  jl.cost_centre_cd,
  jl.posting_dt AS posting_date,
  CAST(REPLACE(jl.period_cd, '-', '') AS STRING) AS accounting_period,
  COALESCE(jl.debit_amt, 0) - COALESCE(jl.credit_amt, 0) AS amount_local,
  jl.currency_cd,
  CASE WHEN jl.currency_cd = 'AUD' THEN 1 ELSE fx.rate_to_aud END AS fx_rate,
  ROUND(
    (
      COALESCE(jl.debit_amt, 0) - COALESCE(jl.credit_amt, 0)
    ) * CASE WHEN jl.currency_cd = 'AUD' THEN 1 ELSE fx.rate_to_aud END,
    2
  ) AS amount_aud,
  jl.source_ref
FROM jl
LEFT JOIN {{ ref('dim_gl_account') }} AS a
  ON a.account_cd = jl.account_cd
LEFT JOIN fx
  ON fx.currency_cd = jl.currency_cd
  AND jl.posting_dt >= fx.rate_dt
  AND (
    jl.posting_dt < fx.next_rate_dt OR fx.next_rate_dt IS NULL
  )
WHERE
  jl.rn = 1
) AS src
{% if is_incremental() %}
WHERE accounting_period IN ((DATE_FORMAT(DATE_ADD(MONTH, -1, {{ business_date() }}), 'yyyyMM')), (DATE_FORMAT({{ business_date() }}, 'yyyyMM')))
{% endif %}
