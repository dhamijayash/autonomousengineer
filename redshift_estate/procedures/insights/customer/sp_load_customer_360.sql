/* Daily snapshot of insights_customer.customer_360 (idempotent per as_of_date). */
CREATE OR REPLACE PROCEDURE insights_customer.sp_load_customer_360(p_batch_id BIGINT, p_business_date DATE)
AS $$
DECLARE
    v_rows INTEGER := 0;
BEGIN
    DELETE FROM insights_customer.customer_360 WHERE as_of_date = TRUNC(GETDATE());

    INSERT INTO insights_customer.customer_360 (
        party_id, full_name, age_band, primary_state_cd, active_policy_count, total_written_premium,
        open_claim_count, total_claims_incurred, lifetime_loss_ratio, tenure_years, customer_segment,
        as_of_date, _batch_id)
    SELECT party_id, full_name, age_band, primary_state_cd, active_policy_count, total_written_premium,
           open_claim_count, total_claims_incurred, lifetime_loss_ratio, tenure_years, customer_segment,
           as_of_date, p_batch_id
      FROM insights_customer.v_customer_360;
    GET DIAGNOSTICS v_rows := ROW_COUNT;

    -- keep 400 days of snapshots
    DELETE FROM insights_customer.customer_360 WHERE as_of_date < DATEADD(day, -400, TRUNC(GETDATE()));

    RAISE INFO 'customer_360 batch %: rows=%', p_batch_id, v_rows;
END;
$$ LANGUAGE plpgsql;
