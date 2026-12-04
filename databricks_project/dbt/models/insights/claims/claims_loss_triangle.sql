-- Migrated from Redshift insights_claims.claims_loss_triangle (view insights_claims.v_claims_loss_triangle; load: full_refresh)
{{ config(
    materialized='table',
    liquid_clustered_by=['product_line', 'accident_year']
) }}

SELECT
    product_line,
    accident_year,
    development_month,
    incremental_paid,
    cumulative_paid,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
WITH paid AS (
  SELECT
    COALESCE(dp.product_line, 'Unknown') AS product_line,
    CAST(EXTRACT(YEAR FROM c.loss_date) AS INT) AS accident_year,
    CAST(MONTHS_BETWEEN(ct.txn_date, DATE_TRUNC('YEAR', c.loss_date)) AS INT) + 1 AS development_month,
    SUM(ct.paid_amt) AS incremental_paid
  FROM {{ ref('claim_transaction') }} AS ct
  JOIN {{ ref('claim') }} AS c
    ON c.claim_no = ct.claim_no
  LEFT JOIN {{ ref('dim_policy') }} AS dp
    ON dp.policy_no = c.policy_no AND dp.is_current = TRUE
  WHERE
    ct.txn_type = 'PAYMENT'
  GROUP BY
    1,
    2,
    3
)
SELECT
  product_line,
  accident_year,
  development_month,
  incremental_paid,
  SUM(incremental_paid) OVER (
    PARTITION BY product_line, accident_year
    ORDER BY development_month NULLS LAST
    ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
  ) AS cumulative_paid
FROM paid
) AS src
