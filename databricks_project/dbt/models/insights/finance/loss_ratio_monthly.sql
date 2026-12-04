-- Migrated from Redshift insights_finance.loss_ratio_monthly (view insights_finance.v_loss_ratio_monthly, procedure insights_finance.sp_load_loss_ratio_monthly; load: procedure)
{{ config(
    materialized='table',
    liquid_clustered_by=['accounting_period']
) }}

SELECT
    accounting_period,
    product_line,
    gross_written_premium,
    gross_incurred,
    ceded_premium,
    ceded_claims,
    net_premium,
    net_incurred,
    gross_loss_ratio,
    net_loss_ratio,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
WITH prem AS (
  SELECT
    pt.accounting_period,
    dp.product_line,
    SUM(pt.gross_written_premium) AS gwp
  FROM {{ ref('premium_transaction') }} AS pt
  JOIN {{ ref('dim_policy') }} AS dp
    ON dp.policy_no = pt.policy_no AND dp.is_current = TRUE
  GROUP BY
    1,
    2
), clm AS (
  SELECT
    ct.accounting_period,
    dp.product_line,
    SUM(ct.paid_amt + ct.reserve_movement_amt - ct.recovery_amt) AS gross_incurred
  FROM {{ ref('claim_transaction') }} AS ct
  JOIN {{ ref('claim') }} AS c
    ON c.claim_no = ct.claim_no
  JOIN {{ ref('dim_policy') }} AS dp
    ON dp.policy_no = c.policy_no AND dp.is_current = TRUE
  GROUP BY
    1,
    2
), ri AS (
  SELECT
    accounting_period,
    product_line,
    SUM(ceded_premium) AS ceded_premium,
    SUM(ceded_claims) AS ceded_claims
  FROM {{ ref('reinsurance_cession') }}
  GROUP BY
    1,
    2
), keys AS (
  SELECT
    accounting_period,
    product_line
  FROM prem
  UNION
  SELECT
    accounting_period,
    product_line
  FROM clm
)
SELECT
  k.accounting_period,
  k.product_line,
  COALESCE(p.gwp, 0) AS gross_written_premium,
  COALESCE(c.gross_incurred, 0) AS gross_incurred,
  COALESCE(ri.ceded_premium, 0) AS ceded_premium,
  COALESCE(ri.ceded_claims, 0) AS ceded_claims,
  COALESCE(p.gwp, 0) - COALESCE(ri.ceded_premium, 0) AS net_premium,
  COALESCE(c.gross_incurred, 0) - COALESCE(ri.ceded_claims, 0) AS net_incurred,
  ROUND(COALESCE(c.gross_incurred, 0) / NULLIF(p.gwp, 0), 4) AS gross_loss_ratio,
  ROUND(
    (
      COALESCE(c.gross_incurred, 0) - COALESCE(ri.ceded_claims, 0)
    ) / NULLIF(COALESCE(p.gwp, 0) - COALESCE(ri.ceded_premium, 0), 0),
    4
  ) AS net_loss_ratio
FROM keys AS k
LEFT JOIN prem AS p
  ON p.accounting_period = k.accounting_period AND p.product_line = k.product_line
LEFT JOIN clm AS c
  ON c.accounting_period = k.accounting_period AND c.product_line = k.product_line
LEFT JOIN ri
  ON ri.accounting_period = k.accounting_period AND ri.product_line = k.product_line
) AS src
