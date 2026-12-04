-- Migrated from Redshift insights_policy.policy_inforce_snapshot (view insights_policy.v_policy_inforce_snapshot; load: delete_insert)
{{ config(
    materialized='incremental',
    incremental_strategy='insert_overwrite',
    partition_by=['snapshot_date']
) }}

SELECT
    snapshot_date,
    product_line,
    state_cd,
    inforce_count,
    total_sum_insured,
    avg_term_months,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
SELECT
  CAST(CURRENT_TIMESTAMP() AS DATE) AS snapshot_date,
  dp.product_line,
  dp.state_cd,
  COUNT(*) AS inforce_count,
  SUM(dp.sum_insured) AS total_sum_insured,
  ROUND(AVG(CAST(dp.policy_term_months AS DECIMAL(9, 2))), 2) AS avg_term_months
FROM {{ ref('dim_policy') }} AS dp
WHERE
  dp.is_current = TRUE
  AND dp.policy_status = 'IN_FORCE'
  AND CAST(CURRENT_TIMESTAMP() AS DATE) BETWEEN dp.inception_date AND dp.expiry_date
GROUP BY
  1,
  2,
  3
) AS src
