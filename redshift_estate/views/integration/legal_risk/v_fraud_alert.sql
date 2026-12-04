/* Loaded via MERGE in procedures/integration/legal_risk/sp_merge_fraud_alert.sql.
   `details` is a SUPER column (JSON from the fraud engine). */
CREATE OR REPLACE VIEW integration_legal_risk.v_fraud_alert AS
SELECT
    f.alert_id,
    f.claim_no,
    UPPER(f.rule_cd) AS rule_cd,
    f.score AS fraud_score,
    CASE
        WHEN f.score >= 0.85 THEN 'CRITICAL'
        WHEN f.score >= 0.65 THEN 'HIGH'
        WHEN f.score >= 0.40 THEN 'MEDIUM'
        ELSE 'LOW'
    END AS score_band,
    f.alert_ts,
    UPPER(NVL(f.disposition, 'PENDING')) AS disposition,
    (UPPER(f.disposition) = 'CONFIRMED') AS is_confirmed_fraud,
    f.investigator_id,
    NVL(f.details.detection.channel::VARCHAR(30), 'UNKNOWN') AS detection_channel
FROM (
    SELECT ra.*,
           ROW_NUMBER() OVER (PARTITION BY ra.alert_id ORDER BY ra.alert_ts DESC, ra._load_ts DESC) AS rn
    FROM ingestion_legal_risk.raw_fraud_alert ra
) f
WHERE f.rn = 1;
