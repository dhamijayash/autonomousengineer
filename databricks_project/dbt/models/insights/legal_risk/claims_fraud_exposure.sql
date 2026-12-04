-- Migrated from Redshift insights_legal_risk.claims_fraud_exposure (view insights_legal_risk.v_claims_fraud_exposure, procedure insights_legal_risk.sp_load_claims_fraud_exposure; load: procedure)
{{ config(
    materialized='incremental',
    incremental_strategy='replace_where',
    incremental_predicates=["month_start >= (CAST(DATE_TRUNC('MONTH', DATE_ADD(MONTH, -24, " ~ business_date() ~ ")) AS DATE))"],
    liquid_clustered_by=['month_start']
) }}

SELECT
    month_start,
    product_line,
    loss_cause,
    claims_reported,
    alerts_raised,
    confirmed_fraud,
    fraud_rate_pct,
    confirmed_fraud_incurred,
    litigated_claims,
    litigation_exposure,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
WITH fa AS (
  SELECT
    claim_no,
    COUNT(*) AS alerts,
    BOOL_OR(is_confirmed_fraud) AS confirmed
  FROM {{ ref('fraud_alert') }}
  GROUP BY
    claim_no
), lit AS (
  SELECT
    claim_no,
    SUM(estimated_exposure) AS exposure
  FROM {{ ref('litigation_case') }}
  WHERE
    is_open = TRUE
  GROUP BY
    claim_no
)
SELECT
  CAST(DATE_TRUNC('MONTH', c.reported_date) AS DATE) AS month_start,
  COALESCE(dp.product_line, 'Unknown') AS product_line,
  c.loss_cause,
  COUNT(*) AS claims_reported,
  SUM(COALESCE(fa.alerts, 0)) AS alerts_raised,
  SUM(CASE WHEN fa.confirmed THEN 1 ELSE 0 END) AS confirmed_fraud,
  ROUND(
    CAST(SUM(CASE WHEN fa.confirmed THEN 1 ELSE 0 END) AS DECIMAL(18, 4)) / COUNT(*) * 100,
    4
  ) AS fraud_rate_pct,
  SUM(CASE WHEN fa.confirmed THEN c.total_incurred ELSE 0 END) AS confirmed_fraud_incurred,
  SUM(CASE WHEN NOT lit.claim_no IS NULL THEN 1 ELSE 0 END) AS litigated_claims,
  SUM(COALESCE(lit.exposure, 0)) AS litigation_exposure
FROM {{ ref('claim') }} AS c
LEFT JOIN {{ ref('dim_policy') }} AS dp
  ON dp.policy_no = c.policy_no AND dp.is_current = TRUE
LEFT JOIN fa
  ON fa.claim_no = c.claim_no
LEFT JOIN lit
  ON lit.claim_no = c.claim_no
GROUP BY
  1,
  2,
  3
) AS src
{% if is_incremental() %}
WHERE month_start >= (CAST(DATE_TRUNC('MONTH', DATE_ADD(MONTH, -24, {{ business_date() }})) AS DATE))
{% endif %}
