-- Migrated from Redshift insights_finance.combined_ratio_quarterly (view insights_finance.v_combined_ratio_quarterly; load: full_refresh)
{{ config(
    materialized='table',
    liquid_clustered_by=['fiscal_quarter']
) }}

SELECT
    fiscal_quarter,
    product_line,
    net_premium,
    net_incurred,
    allocated_expenses,
    loss_ratio,
    expense_ratio,
    combined_ratio,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
WITH q AS (
  SELECT
    {{ f_fiscal_quarter('lr.accounting_period') }} AS fiscal_quarter,
    lr.product_line,
    SUM(lr.net_premium) AS net_premium,
    SUM(lr.net_incurred) AS net_incurred
  FROM {{ ref('loss_ratio_monthly') }} AS lr
  GROUP BY
    1,
    2
), exp AS (
  SELECT
    {{ f_fiscal_quarter('gl.accounting_period') }} AS fiscal_quarter,
    SUM(gl.amount_aud) AS total_expenses
  FROM {{ ref('gl_journal_line') }} AS gl
  WHERE
    gl.account_type = 'EXPENSE'
  GROUP BY
    1
), alloc AS (
  SELECT
    q.*,
    q.net_premium / NULLIF(SUM(q.net_premium) OVER (PARTITION BY q.fiscal_quarter), 0) AS premium_share
  FROM q
)
SELECT
  a.fiscal_quarter,
  a.product_line,
  a.net_premium,
  a.net_incurred,
  ROUND(COALESCE(e.total_expenses, 0) * COALESCE(a.premium_share, 0), 2) AS allocated_expenses,
  ROUND(a.net_incurred / NULLIF(a.net_premium, 0), 4) AS loss_ratio,
  ROUND(
    COALESCE(e.total_expenses, 0) * COALESCE(a.premium_share, 0) / NULLIF(a.net_premium, 0),
    4
  ) AS expense_ratio,
  ROUND(
    (
      a.net_incurred + COALESCE(e.total_expenses, 0) * COALESCE(a.premium_share, 0)
    ) / NULLIF(a.net_premium, 0),
    4
  ) AS combined_ratio
FROM alloc AS a
LEFT JOIN exp AS e
  ON e.fiscal_quarter = a.fiscal_quarter
) AS src
