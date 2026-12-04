/* Reloads the last 24 months of insights_legal_risk.claims_fraud_exposure. */
CREATE OR REPLACE PROCEDURE insights_legal_risk.sp_load_claims_fraud_exposure(p_batch_id BIGINT, p_business_date DATE)
AS $$
DECLARE
    v_from_month DATE := DATE_TRUNC('month', DATEADD(month, -24, p_business_date))::DATE;
    v_rows       INTEGER := 0;
BEGIN
    DELETE FROM insights_legal_risk.claims_fraud_exposure WHERE month_start >= v_from_month;

    INSERT INTO insights_legal_risk.claims_fraud_exposure (
        month_start, product_line, loss_cause, claims_reported, alerts_raised, confirmed_fraud,
        fraud_rate_pct, confirmed_fraud_incurred, litigated_claims, litigation_exposure, _batch_id)
    SELECT month_start, product_line, loss_cause, claims_reported, alerts_raised, confirmed_fraud,
           fraud_rate_pct, confirmed_fraud_incurred, litigated_claims, litigation_exposure, p_batch_id
      FROM insights_legal_risk.v_claims_fraud_exposure
     WHERE month_start >= v_from_month;
    GET DIAGNOSTICS v_rows := ROW_COUNT;

    RAISE INFO 'claims_fraud_exposure batch %: from % rows=%', p_batch_id, v_from_month, v_rows;
END;
$$ LANGUAGE plpgsql;
