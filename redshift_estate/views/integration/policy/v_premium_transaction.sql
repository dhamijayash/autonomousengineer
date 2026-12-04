/* Incremental source for integration_policy.premium_transaction
   (MERGE in procedures/integration/policy/sp_merge_premium_transaction.sql). */
CREATE OR REPLACE VIEW integration_policy.v_premium_transaction AS
SELECT
    t.txn_id,
    t.policy_no,
    DECODE(t.txn_type, 'NB', 'NEW_BUSINESS', 'REN', 'RENEWAL', 'END', 'ENDORSEMENT',
           'CAN', 'CANCELLATION', 'REI', 'REINSTATEMENT', 'OTHER') AS txn_type,
    t.txn_dt AS txn_date,
    t.effective_dt AS effective_date,
    TO_CHAR(t.txn_dt, 'YYYYMM') AS accounting_period,
    CASE WHEN t.txn_type = 'CAN' THEN -ABS(t.gross_premium) ELSE t.gross_premium END AS gross_written_premium,
    NVL(t.tax_amt, 0) AS tax_amt,
    NVL(t.commission_amt, 0) AS commission_amt,
    CASE WHEN t.txn_type = 'CAN' THEN -ABS(t.gross_premium) ELSE t.gross_premium END
        - NVL(t.commission_amt, 0) AS net_premium,
    NVL(t.currency_cd, 'AUD') AS currency_cd,
    t.updated_ts AS source_updated_ts
FROM (
    SELECT rt.*,
           ROW_NUMBER() OVER (PARTITION BY rt.txn_id ORDER BY rt.updated_ts DESC, rt._load_ts DESC) AS rn
    FROM ingestion_policy.raw_premium_transaction rt
) t
WHERE t.rn = 1;
