{% snapshot snap_dim_policy %}
{{ config(target_schema='integration_policy', unique_key='policy_no', strategy='check', check_cols=['row_hash'], file_format='delta') }}

WITH latest_policy AS (
  SELECT
    p.*,
    ROW_NUMBER() OVER (
      PARTITION BY p.policy_no
      ORDER BY p.updated_ts DESC NULLS FIRST, p._load_ts DESC NULLS FIRST
    ) AS rn
  FROM {{ source('ingestion_policy', 'raw_policy') }} AS p
), endorsements AS (
  SELECT
    e.policy_no,
    COUNT(DISTINCT e.endorsement_id) AS endorsement_count
  FROM {{ source('ingestion_policy', 'raw_endorsement') }} AS e
  GROUP BY
    e.policy_no
), base AS (
  SELECT
    lp.policy_no,
    UPPER(lp.product_cd) AS product_cd,
    CASE UPPER(lp.product_cd)
      WHEN 'MOT'
      THEN 'Motor'
      WHEN 'HOM'
      THEN 'Home'
      WHEN 'CTP'
      THEN 'CTP'
      WHEN 'LIF'
      THEN 'Life'
      WHEN 'COM'
      THEN 'Commercial'
      WHEN 'TRV'
      THEN 'Travel'
      ELSE 'Other'
    END AS product_line,
    lp.party_id,
    lp.broker_id,
    TO_DATE(lp.inception_dt, 'yyyyMMdd') AS inception_date,
    TO_DATE(lp.expiry_dt, 'yyyyMMdd') AS expiry_date,
    CASE
      WHEN lp.status_cd = 'IF'
      THEN 'IN_FORCE'
      WHEN lp.status_cd = 'CN'
      THEN 'CANCELLED'
      WHEN lp.status_cd = 'LA'
      THEN 'LAPSED'
      WHEN lp.status_cd = 'EX'
      THEN 'EXPIRED'
      ELSE 'UNKNOWN'
    END AS policy_status,
    lp.sum_insured,
    COALESCE(lp.currency_cd, 'AUD') AS currency_cd,
    CASE
      WHEN lp.channel_cd = 'DIR'
      THEN 'DIRECT'
      WHEN lp.channel_cd = 'BRK'
      THEN 'BROKER'
      WHEN lp.channel_cd = 'AGG'
      THEN 'AGGREGATOR'
      WHEN lp.channel_cd = 'PTN'
      THEN 'PARTNER'
      ELSE 'OTHER'
    END AS channel,
    UPPER(lp.state_cd) AS state_cd,
    COALESCE(e.endorsement_count, 0) AS endorsement_count
  FROM latest_policy AS lp
  LEFT JOIN endorsements AS e
    ON e.policy_no = lp.policy_no
  WHERE
    lp.rn = 1 AND lp.status_cd <> 'QT' /* quotes are not policies */
)
SELECT
  policy_no,
  product_cd,
  product_line,
  party_id,
  broker_id,
  inception_date,
  expiry_date,
  policy_status,
  sum_insured,
  currency_cd,
  channel,
  state_cd,
  CAST(MONTHS_BETWEEN(expiry_date, inception_date) AS INT) AS policy_term_months,
  endorsement_count,
  MD5(
    COALESCE(product_cd, '') || '|' || COALESCE(party_id, '') || '|' || COALESCE(broker_id, '') || '|' || COALESCE(CAST(inception_date AS STRING), '') || '|' || COALESCE(CAST(expiry_date AS STRING), '') || '|' || COALESCE(policy_status, '') || '|' || COALESCE(CAST(sum_insured AS STRING), '') || '|' || COALESCE(channel, '') || '|' || COALESCE(state_cd, '') || '|' || CAST(endorsement_count AS STRING)
  ) AS row_hash
FROM base

{% endsnapshot %}
