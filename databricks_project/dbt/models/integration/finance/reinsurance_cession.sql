-- Migrated from Redshift integration_finance.reinsurance_cession (view integration_finance.v_reinsurance_cession; load: full_refresh)
{{ config(
    materialized='table',
    liquid_clustered_by=['accounting_period']
) }}

SELECT
    treaty_id,
    treaty_type,
    reinsurer_name,
    product_line,
    accounting_period,
    ceded_premium,
    ceded_claims,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
WITH treaty AS (
  SELECT DISTINCT
    treaty_id,
    treaty_type,
    reinsurer_name,
    product_cd,
    cession_pct,
    retention_amt,
    limit_amt,
    start_dt,
    end_dt
  FROM {{ source('ingestion_finance', 'raw_reinsurance_treaty') }}
), prem AS (
  SELECT
    dp.product_cd,
    dp.product_line,
    pt.accounting_period,
    pt.txn_date,
    pt.gross_written_premium
  FROM {{ ref('premium_transaction') }} AS pt
  JOIN {{ ref('dim_policy') }} AS dp
    ON dp.policy_no = pt.policy_no AND dp.is_current = TRUE
), clm AS (
  SELECT
    dp.product_cd,
    dp.product_line,
    ct.accounting_period,
    ct.txn_date,
    ct.claim_no,
    ct.paid_amt,
    c.total_incurred
  FROM {{ ref('claim_transaction') }} AS ct
  JOIN {{ ref('claim') }} AS c
    ON c.claim_no = ct.claim_no
  JOIN {{ ref('dim_policy') }} AS dp
    ON dp.policy_no = c.policy_no AND dp.is_current = TRUE
  WHERE
    ct.paid_amt <> 0
), ceded_prem AS (
  SELECT
    t.treaty_id,
    p.product_line,
    p.accounting_period,
    SUM(p.gross_written_premium * t.cession_pct / 100) AS ceded_premium
  FROM treaty AS t
  JOIN prem AS p
    ON p.product_cd = t.product_cd AND p.txn_date BETWEEN t.start_dt AND t.end_dt
  GROUP BY
    1,
    2,
    3
), ceded_clm AS (
  SELECT
    t.treaty_id,
    c.product_line,
    c.accounting_period,
    SUM(
      CASE
        WHEN t.treaty_type = 'QS'
        THEN c.paid_amt * t.cession_pct / 100
        WHEN t.treaty_type = 'XOL' AND c.total_incurred > t.retention_amt
        THEN c.paid_amt * LEAST(c.total_incurred - t.retention_amt, t.limit_amt) / NULLIF(c.total_incurred, 0)
        ELSE 0
      END
    ) AS ceded_claims
  FROM treaty AS t
  JOIN clm AS c
    ON c.product_cd = t.product_cd AND c.txn_date BETWEEN t.start_dt AND t.end_dt
  GROUP BY
    1,
    2,
    3
)
SELECT
  t.treaty_id,
  t.treaty_type,
  t.reinsurer_name,
  COALESCE(cp.product_line, cc.product_line) AS product_line,
  COALESCE(cp.accounting_period, cc.accounting_period) AS accounting_period,
  ROUND(COALESCE(cp.ceded_premium, 0), 2) AS ceded_premium,
  ROUND(COALESCE(cc.ceded_claims, 0), 2) AS ceded_claims
FROM ceded_prem AS cp
FULL OUTER JOIN ceded_clm AS cc
  ON cc.treaty_id = cp.treaty_id
  AND cc.product_line = cp.product_line
  AND cc.accounting_period = cp.accounting_period
JOIN treaty AS t
  ON t.treaty_id = COALESCE(cp.treaty_id, cc.treaty_id)
) AS src
