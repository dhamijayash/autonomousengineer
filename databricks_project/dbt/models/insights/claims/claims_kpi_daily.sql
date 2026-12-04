-- Migrated from Redshift insights_claims.claims_kpi_daily (view insights_claims.v_claims_kpi_daily, procedure insights_claims.sp_load_claims_kpi_daily; load: procedure)
{{ config(
    materialized='incremental',
    incremental_strategy='replace_where',
    incremental_predicates=["kpi_date BETWEEN (DATE_ADD(" ~ business_date() ~ ", -30)) AND " ~ business_date()],
    liquid_clustered_by=['kpi_date']
) }}

SELECT
    kpi_date,
    product_line,
    loss_state_cd,
    new_claims,
    closed_claims,
    open_claims,
    paid_amt,
    incurred_amt,
    avg_report_lag_days,
    cat_claim_pct,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
SELECT
  c.reported_date AS kpi_date,
  COALESCE(dp.product_line, 'Unknown') AS product_line,
  c.loss_state_cd,
  COUNT(*) AS new_claims,
  SUM(CASE WHEN c.claim_status = 'CLOSED' THEN 1 ELSE 0 END) AS closed_claims,
  SUM(CASE WHEN c.is_open THEN 1 ELSE 0 END) AS open_claims,
  SUM(c.total_paid) AS paid_amt,
  SUM(c.total_incurred) AS incurred_amt,
  ROUND(AVG(CAST(c.report_lag_days AS DECIMAL(9, 2))), 2) AS avg_report_lag_days,
  ROUND(
    CAST(SUM(CASE WHEN c.is_catastrophe THEN 1 ELSE 0 END) AS DECIMAL(18, 4)) / COUNT(*),
    4
  ) AS cat_claim_pct
FROM {{ ref('claim') }} AS c
LEFT JOIN {{ ref('dim_policy') }} AS dp
  ON dp.policy_no = c.policy_no AND dp.is_current = TRUE
GROUP BY
  1,
  2,
  3
) AS src
{% if is_incremental() %}
WHERE kpi_date BETWEEN (DATE_ADD({{ business_date() }}, -30)) AND {{ business_date() }}
{% endif %}
