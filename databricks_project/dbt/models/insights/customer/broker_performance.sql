-- Migrated from Redshift insights_customer.broker_performance (view insights_customer.v_broker_performance; load: full_refresh)
{{ config(
    materialized='table',
    liquid_clustered_by=['month_start', 'broker_id']
) }}

SELECT
    broker_id,
    broker_name,
    region_cd,
    month_start,
    new_policies,
    gross_written_premium,
    claims_incurred,
    loss_ratio,
    rank_in_region,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
WITH prem AS (
  SELECT
    dp.broker_id,
    CAST(DATE_TRUNC('MONTH', pt.txn_date) AS DATE) AS month_start,
    COUNT(DISTINCT CASE WHEN pt.txn_type = 'NEW_BUSINESS' THEN pt.policy_no END) AS new_policies,
    SUM(pt.gross_written_premium) AS gross_written_premium
  FROM {{ ref('premium_transaction') }} AS pt
  JOIN {{ ref('dim_policy') }} AS dp
    ON dp.policy_no = pt.policy_no AND dp.is_current = TRUE
  WHERE
    dp.channel = 'BROKER'
  GROUP BY
    1,
    2
), clm AS (
  SELECT
    dp.broker_id,
    CAST(DATE_TRUNC('MONTH', c.reported_date) AS DATE) AS month_start,
    SUM(c.total_incurred) AS claims_incurred
  FROM {{ ref('claim') }} AS c
  JOIN {{ ref('dim_policy') }} AS dp
    ON dp.policy_no = c.policy_no AND dp.is_current = TRUE
  WHERE
    dp.channel = 'BROKER'
  GROUP BY
    1,
    2
)
SELECT
  b.broker_id,
  b.broker_name,
  b.region_cd,
  p.month_start,
  p.new_policies,
  p.gross_written_premium,
  COALESCE(c.claims_incurred, 0) AS claims_incurred,
  ROUND(COALESCE(c.claims_incurred, 0) / NULLIF(p.gross_written_premium, 0), 4) AS loss_ratio,
  RANK() OVER (
    PARTITION BY b.region_cd, p.month_start
    ORDER BY p.gross_written_premium DESC NULLS FIRST
  ) AS rank_in_region
FROM prem AS p
JOIN {{ ref('dim_broker') }} AS b
  ON b.broker_id = p.broker_id
LEFT JOIN clm AS c
  ON c.broker_id = p.broker_id AND c.month_start = p.month_start
) AS src
