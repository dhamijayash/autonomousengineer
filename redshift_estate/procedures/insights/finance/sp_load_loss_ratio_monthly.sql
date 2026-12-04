/* Full refresh of insights_finance.loss_ratio_monthly with a reconciliation check against GWP. */
CREATE OR REPLACE PROCEDURE insights_finance.sp_load_loss_ratio_monthly(p_batch_id BIGINT, p_business_date DATE)
AS $$
DECLARE
    v_rows     INTEGER := 0;
    v_gwp_src  NUMERIC(18, 2);
    v_gwp_tgt  NUMERIC(18, 2);
BEGIN
    TRUNCATE TABLE insights_finance.loss_ratio_monthly;

    INSERT INTO insights_finance.loss_ratio_monthly (
        accounting_period, product_line, gross_written_premium, gross_incurred, ceded_premium,
        ceded_claims, net_premium, net_incurred, gross_loss_ratio, net_loss_ratio, _batch_id)
    SELECT accounting_period, product_line, gross_written_premium, gross_incurred, ceded_premium,
           ceded_claims, net_premium, net_incurred, gross_loss_ratio, net_loss_ratio, p_batch_id
      FROM insights_finance.v_loss_ratio_monthly;
    GET DIAGNOSTICS v_rows := ROW_COUNT;

    SELECT NVL(SUM(pt.gross_written_premium), 0) INTO v_gwp_src
      FROM integration_policy.premium_transaction pt
      JOIN integration_policy.dim_policy dp ON dp.policy_no = pt.policy_no AND dp.is_current = TRUE;
    SELECT NVL(SUM(gross_written_premium), 0) INTO v_gwp_tgt FROM insights_finance.loss_ratio_monthly;

    IF ABS(v_gwp_src - v_gwp_tgt) > 1.00 THEN
        RAISE EXCEPTION 'loss_ratio_monthly GWP reconciliation failed: source=% target=%', v_gwp_src, v_gwp_tgt;
    END IF;

    RAISE INFO 'loss_ratio_monthly batch %: rows=% gwp=%', p_batch_id, v_rows, v_gwp_tgt;
END;
$$ LANGUAGE plpgsql;
