/* Restates the trailing 30 days of insights_claims.claims_kpi_daily up to the business date. */
CREATE OR REPLACE PROCEDURE insights_claims.sp_load_claims_kpi_daily(p_batch_id BIGINT, p_business_date DATE)
AS $$
DECLARE
    v_from_date DATE := DATEADD(day, -30, p_business_date);
    v_rows      INTEGER := 0;
BEGIN
    DELETE FROM insights_claims.claims_kpi_daily
     WHERE kpi_date BETWEEN v_from_date AND p_business_date;

    INSERT INTO insights_claims.claims_kpi_daily (
        kpi_date, product_line, loss_state_cd, new_claims, closed_claims, open_claims,
        paid_amt, incurred_amt, avg_report_lag_days, cat_claim_pct, _batch_id)
    SELECT kpi_date, product_line, loss_state_cd, new_claims, closed_claims, open_claims,
           paid_amt, incurred_amt, avg_report_lag_days, cat_claim_pct, p_batch_id
      FROM insights_claims.v_claims_kpi_daily
     WHERE kpi_date BETWEEN v_from_date AND p_business_date;
    GET DIAGNOSTICS v_rows := ROW_COUNT;

    RAISE INFO 'claims_kpi_daily batch %: % to % rows=%', p_batch_id, v_from_date, p_business_date, v_rows;
END;
$$ LANGUAGE plpgsql;
