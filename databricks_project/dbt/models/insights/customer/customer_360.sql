-- Migrated from Redshift insights_customer.customer_360 (view insights_customer.v_customer_360, procedure insights_customer.sp_load_customer_360; load: procedure)
{{ config(
    materialized='incremental',
    incremental_strategy='replace_where',
    incremental_predicates=["as_of_date = CAST(CURRENT_TIMESTAMP() AS DATE)"],
    liquid_clustered_by=['as_of_date', 'party_id']
) }}

SELECT
    party_id,
    full_name,
    age_band,
    primary_state_cd,
    active_policy_count,
    total_written_premium,
    open_claim_count,
    total_claims_incurred,
    lifetime_loss_ratio,
    tenure_years,
    customer_segment,
    as_of_date,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
WITH pol AS (
  SELECT
    dp.party_id,
    COUNT(DISTINCT CASE WHEN dp.policy_status = 'IN_FORCE' THEN dp.policy_no END) AS active_policy_count,
    MIN(dp.inception_date) AS first_inception_date
  FROM {{ ref('dim_policy') }} AS dp
  WHERE
    dp.is_current = TRUE
  GROUP BY
    dp.party_id
), prem AS (
  SELECT
    dp.party_id,
    SUM(pt.gross_written_premium) AS total_written_premium
  FROM {{ ref('premium_transaction') }} AS pt
  JOIN {{ ref('dim_policy') }} AS dp
    ON dp.policy_no = pt.policy_no AND dp.is_current = TRUE
  GROUP BY
    dp.party_id
), clm AS (
  SELECT
    dp.party_id,
    SUM(CASE WHEN c.is_open THEN 1 ELSE 0 END) AS open_claim_count,
    SUM(c.total_incurred) AS total_claims_incurred
  FROM {{ ref('claim') }} AS c
  JOIN {{ ref('dim_policy') }} AS dp
    ON dp.policy_no = c.policy_no AND dp.is_current = TRUE
  GROUP BY
    dp.party_id
)
SELECT
  dc.party_id,
  dc.full_name,
  dc.age_band,
  dc.primary_state_cd,
  COALESCE(pol.active_policy_count, 0) AS active_policy_count,
  COALESCE(prem.total_written_premium, 0) AS total_written_premium,
  COALESCE(clm.open_claim_count, 0) AS open_claim_count,
  COALESCE(clm.total_claims_incurred, 0) AS total_claims_incurred,
  ROUND(COALESCE(clm.total_claims_incurred, 0) / NULLIF(prem.total_written_premium, 0), 4) AS lifetime_loss_ratio,
  CAST(MONTHS_BETWEEN(CURRENT_TIMESTAMP(), pol.first_inception_date) / 12 AS INT) AS tenure_years,
  CASE
    WHEN COALESCE(prem.total_written_premium, 0) >= 10000
    AND COALESCE(pol.active_policy_count, 0) >= 3
    THEN 'PLATINUM'
    WHEN COALESCE(prem.total_written_premium, 0) >= 5000
    THEN 'GOLD'
    WHEN COALESCE(pol.active_policy_count, 0) >= 1
    THEN 'STANDARD'
    ELSE 'LAPSED'
  END AS customer_segment,
  CAST(CURRENT_TIMESTAMP() AS DATE) AS as_of_date
FROM {{ ref('dim_customer') }} AS dc
LEFT JOIN pol
  ON pol.party_id = dc.party_id
LEFT JOIN prem
  ON prem.party_id = dc.party_id
LEFT JOIN clm
  ON clm.party_id = dc.party_id
WHERE
  dc.is_current = TRUE
) AS src
{% if is_incremental() %}
WHERE as_of_date = CAST(CURRENT_TIMESTAMP() AS DATE)
{% endif %}
