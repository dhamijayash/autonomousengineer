/* Reload open accounting periods (current + prior month) of integration_finance.gl_journal_line. */
CREATE OR REPLACE PROCEDURE integration_finance.sp_load_gl_journal_line(p_batch_id BIGINT, p_business_date DATE)
AS $$
DECLARE
    v_current_period CHAR(6) := TO_CHAR(p_business_date, 'YYYYMM');
    v_prior_period   CHAR(6) := TO_CHAR(DATEADD(month, -1, p_business_date), 'YYYYMM');
    v_rows           INTEGER := 0;
    v_unmapped       INTEGER := 0;
BEGIN
    DELETE FROM integration_finance.gl_journal_line
     WHERE accounting_period IN (v_prior_period, v_current_period);

    INSERT INTO integration_finance.gl_journal_line (
        journal_id, journal_line_no, account_cd, account_type, cost_centre_cd, posting_date,
        accounting_period, amount_local, currency_cd, fx_rate, amount_aud, source_ref, _batch_id)
    SELECT journal_id, journal_line_no, account_cd, account_type, cost_centre_cd, posting_date,
           accounting_period, amount_local, currency_cd, fx_rate, amount_aud, source_ref, p_batch_id
      FROM integration_finance.v_gl_journal_line
     WHERE accounting_period IN (v_prior_period, v_current_period);
    GET DIAGNOSTICS v_rows := ROW_COUNT;

    SELECT COUNT(*) INTO v_unmapped
      FROM integration_finance.gl_journal_line
     WHERE accounting_period IN (v_prior_period, v_current_period)
       AND (account_type = 'UNMAPPED' OR fx_rate IS NULL);

    IF v_unmapped > 0 THEN
        RAISE WARNING 'gl_journal_line: % rows with unmapped account or missing FX rate', v_unmapped;
    END IF;

    RAISE INFO 'gl_journal_line batch %: periods %/% loaded=%', p_batch_id, v_prior_period, v_current_period, v_rows;
END;
$$ LANGUAGE plpgsql;
