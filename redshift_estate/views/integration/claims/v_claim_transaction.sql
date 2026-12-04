CREATE OR REPLACE VIEW integration_claims.v_claim_transaction AS
SELECT
    t.claim_txn_id,
    t.claim_no,
    DECODE(t.txn_type, 'PAY', 'PAYMENT', 'RES', 'RESERVE_CHANGE', 'REC', 'RECOVERY', 'OTHER') AS txn_type,
    t.txn_dt AS txn_date,
    TO_CHAR(t.txn_dt, 'YYYYMM') AS accounting_period,
    CASE WHEN t.txn_type = 'PAY' THEN t.amount ELSE 0 END AS paid_amt,
    CASE WHEN t.txn_type = 'RES' THEN t.amount ELSE 0 END AS reserve_movement_amt,
    CASE WHEN t.txn_type = 'REC' THEN ABS(t.amount) ELSE 0 END AS recovery_amt,
    NVL(t.currency_cd, 'AUD') AS currency_cd
FROM (
    SELECT rt.*,
           ROW_NUMBER() OVER (PARTITION BY rt.claim_txn_id ORDER BY rt._load_ts DESC) AS rn
    FROM ingestion_claims.raw_claim_transaction rt
) t
WHERE t.rn = 1;
