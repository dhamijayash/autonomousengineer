-- Migrated from Redshift insights_corporate.expense_by_cost_centre (view insights_corporate.v_expense_by_cost_centre; load: full_refresh)
{{ config(
    materialized='table',
    liquid_clustered_by=['accounting_period']
) }}

SELECT
    accounting_period,
    cost_centre_cd,
    cost_centre_name,
    division,
    actual_expense,
    monthly_budget,
    variance_amt,
    variance_pct,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
SELECT
  gl.accounting_period,
  cc.cost_centre_cd,
  cc.cost_centre_name,
  cc.division,
  SUM(gl.amount_aud) AS actual_expense,
  MAX(cc.monthly_budget) AS monthly_budget,
  SUM(gl.amount_aud) - MAX(cc.monthly_budget) AS variance_amt,
  ROUND(
    (
      SUM(gl.amount_aud) - MAX(cc.monthly_budget)
    ) / NULLIF(MAX(cc.monthly_budget), 0) * 100,
    4
  ) AS variance_pct
FROM {{ ref('gl_journal_line') }} AS gl
JOIN {{ ref('dim_cost_centre') }} AS cc
  ON cc.cost_centre_cd = gl.cost_centre_cd
WHERE
  gl.account_type = 'EXPENSE'
GROUP BY
  gl.accounting_period,
  cc.cost_centre_cd,
  cc.cost_centre_name,
  cc.division
) AS src
