/* Watermark-driven incremental MERGE into integration_policy.premium_transaction. */
CREATE OR REPLACE PROCEDURE integration_policy.sp_merge_premium_transaction(p_batch_id BIGINT, p_business_date DATE)
AS $$
DECLARE
    v_watermark     TIMESTAMP;
    v_new_watermark TIMESTAMP;
    v_rows          INTEGER := 0;
BEGIN
    SELECT NVL(MAX(watermark_ts), '1900-01-01'::TIMESTAMP) INTO v_watermark
      FROM etl_control.load_watermark
     WHERE object_name = 'integration_policy.premium_transaction';

    DROP TABLE IF EXISTS stg_premium_txn;
    CREATE TEMP TABLE stg_premium_txn DISTKEY(policy_no) AS
    SELECT *
      FROM integration_policy.v_premium_transaction
     WHERE source_updated_ts > v_watermark;

    MERGE INTO integration_policy.premium_transaction
    USING stg_premium_txn s
       ON premium_transaction.txn_id = s.txn_id
    WHEN MATCHED THEN UPDATE SET
         policy_no = s.policy_no,
         txn_type = s.txn_type,
         txn_date = s.txn_date,
         effective_date = s.effective_date,
         accounting_period = s.accounting_period,
         gross_written_premium = s.gross_written_premium,
         tax_amt = s.tax_amt,
         commission_amt = s.commission_amt,
         net_premium = s.net_premium,
         currency_cd = s.currency_cd,
         source_updated_ts = s.source_updated_ts,
         _batch_id = p_batch_id
    WHEN NOT MATCHED THEN INSERT (
         txn_id, policy_no, txn_type, txn_date, effective_date, accounting_period,
         gross_written_premium, tax_amt, commission_amt, net_premium, currency_cd,
         source_updated_ts, _batch_id)
    VALUES (
         s.txn_id, s.policy_no, s.txn_type, s.txn_date, s.effective_date, s.accounting_period,
         s.gross_written_premium, s.tax_amt, s.commission_amt, s.net_premium, s.currency_cd,
         s.source_updated_ts, p_batch_id);
    GET DIAGNOSTICS v_rows := ROW_COUNT;

    SELECT MAX(source_updated_ts) INTO v_new_watermark FROM stg_premium_txn;
    IF v_new_watermark IS NOT NULL THEN
        CALL etl_control.sp_set_watermark('integration_policy.premium_transaction', v_new_watermark);
    END IF;

    RAISE INFO 'premium_transaction batch %: merged=% (watermark % -> %)',
               p_batch_id, v_rows, v_watermark, NVL(v_new_watermark, v_watermark);
END;
$$ LANGUAGE plpgsql;
