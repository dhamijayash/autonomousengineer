/* MERGE integration_legal_risk.fraud_alert; dispositions change after investigation. */
CREATE OR REPLACE PROCEDURE integration_legal_risk.sp_merge_fraud_alert(p_batch_id BIGINT, p_business_date DATE)
AS $$
DECLARE
    v_rows INTEGER := 0;
BEGIN
    MERGE INTO integration_legal_risk.fraud_alert
    USING integration_legal_risk.v_fraud_alert s
       ON fraud_alert.alert_id = s.alert_id
    WHEN MATCHED THEN UPDATE SET
         claim_no = s.claim_no,
         rule_cd = s.rule_cd,
         fraud_score = s.fraud_score,
         score_band = s.score_band,
         alert_ts = s.alert_ts,
         disposition = s.disposition,
         is_confirmed_fraud = s.is_confirmed_fraud,
         investigator_id = s.investigator_id,
         detection_channel = s.detection_channel,
         _batch_id = p_batch_id
    WHEN NOT MATCHED THEN INSERT (
         alert_id, claim_no, rule_cd, fraud_score, score_band, alert_ts, disposition,
         is_confirmed_fraud, investigator_id, detection_channel, _batch_id)
    VALUES (
         s.alert_id, s.claim_no, s.rule_cd, s.fraud_score, s.score_band, s.alert_ts, s.disposition,
         s.is_confirmed_fraud, s.investigator_id, s.detection_channel, p_batch_id);
    GET DIAGNOSTICS v_rows := ROW_COUNT;

    RAISE INFO 'fraud_alert batch %: merged=%', p_batch_id, v_rows;
END;
$$ LANGUAGE plpgsql;
