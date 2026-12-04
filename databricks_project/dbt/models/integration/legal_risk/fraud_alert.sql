-- Migrated from Redshift integration_legal_risk.fraud_alert (view integration_legal_risk.v_fraud_alert, procedure integration_legal_risk.sp_merge_fraud_alert; load: procedure)
{{ config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='alert_id',
    liquid_clustered_by=['alert_ts', 'claim_no']
) }}

SELECT
    alert_id,
    claim_no,
    rule_cd,
    fraud_score,
    score_band,
    alert_ts,
    disposition,
    is_confirmed_fraud,
    investigator_id,
    detection_channel,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
SELECT
  f.alert_id,
  f.claim_no,
  UPPER(f.rule_cd) AS rule_cd,
  f.score AS fraud_score,
  CASE
    WHEN f.score >= 0.85
    THEN 'CRITICAL'
    WHEN f.score >= 0.65
    THEN 'HIGH'
    WHEN f.score >= 0.40
    THEN 'MEDIUM'
    ELSE 'LOW'
  END AS score_band,
  f.alert_ts,
  UPPER(COALESCE(f.disposition, 'PENDING')) AS disposition,
  (
    UPPER(f.disposition) = 'CONFIRMED'
  ) AS is_confirmed_fraud,
  f.investigator_id,
  COALESCE(CAST(f.details.detection.channel AS STRING), 'UNKNOWN') AS detection_channel
FROM (
  SELECT
    ra.*,
    ROW_NUMBER() OVER (
      PARTITION BY ra.alert_id
      ORDER BY ra.alert_ts DESC NULLS FIRST, ra._load_ts DESC NULLS FIRST
    ) AS rn
  FROM {{ source('ingestion_legal_risk', 'raw_fraud_alert') }} AS ra
) AS f
WHERE
  f.rn = 1
) AS src
