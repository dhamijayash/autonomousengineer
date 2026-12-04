/* Claim-grain transform. Loaded via MERGE in procedures/integration/claims/sp_merge_claim.sql. */
CREATE OR REPLACE VIEW integration_claims.v_claim AS
WITH hdr AS (
    SELECT h.*,
           ROW_NUMBER() OVER (PARTITION BY h.claim_no ORDER BY h.updated_ts DESC, h._load_ts DESC) AS rn
    FROM ingestion_claims.raw_claim_header h
),
txn AS (
    SELECT t.claim_no,
           SUM(CASE WHEN t.txn_type = 'PAY' THEN t.amount ELSE 0 END) AS total_paid,
           SUM(CASE WHEN t.txn_type = 'REC' THEN ABS(t.amount) ELSE 0 END) AS total_recovery
    FROM (
        SELECT DISTINCT claim_txn_id, claim_no, txn_type, amount
        FROM ingestion_claims.raw_claim_transaction
    ) t
    GROUP BY t.claim_no
),
rsv AS (
    SELECT r.claim_no,
           SUM(r.reserve_amt) AS total_reserve
    FROM (
        SELECT rr.claim_no,
               rr.reserve_amt,
               ROW_NUMBER() OVER (PARTITION BY rr.claim_no, rr.reserve_type
                                  ORDER BY rr.valuation_dt DESC, rr._load_ts DESC) AS rn
        FROM ingestion_claims.raw_claim_reserve rr
    ) r
    WHERE r.rn = 1
    GROUP BY r.claim_no
),
cat AS (
    SELECT DISTINCT cat_cd, cat_name, event_start_dt, event_end_dt
    FROM ingestion_claims.raw_catastrophe_event
)
SELECT
    h.claim_no,
    h.policy_no,
    h.loss_dt AS loss_date,
    h.reported_dt AS reported_date,
    DATEDIFF(day, h.loss_dt, h.reported_dt) AS report_lag_days,
    DECODE(h.claim_status, 'O', 'OPEN', 'RO', 'REOPENED', 'C', 'CLOSED', 'W', 'WITHDRAWN',
           'D', 'DECLINED', 'UNKNOWN') AS claim_status,
    CASE h.loss_cause_cd
        WHEN 'COL' THEN 'Collision'
        WHEN 'THF' THEN 'Theft'
        WHEN 'FIR' THEN 'Fire'
        WHEN 'STM' THEN 'Storm'
        WHEN 'FLD' THEN 'Flood'
        WHEN 'WTR' THEN 'Water Damage'
        WHEN 'LIA' THEN 'Liability'
        WHEN 'INJ' THEN 'Injury'
        ELSE 'Other'
    END AS loss_cause,
    UPPER(h.loss_state_cd) AS loss_state_cd,
    h.claimant_party_id,
    h.adjuster_id,
    NULLIF(TRIM(h.catastrophe_cd), '') AS catastrophe_cd,
    cat.cat_name AS catastrophe_name,
    (cat.cat_cd IS NOT NULL) AS is_catastrophe,
    NVL(txn.total_paid, 0) AS total_paid,
    NVL(rsv.total_reserve, 0) AS total_reserve,
    NVL(txn.total_recovery, 0) AS total_recovery,
    NVL(txn.total_paid, 0) + NVL(rsv.total_reserve, 0) - NVL(txn.total_recovery, 0) AS total_incurred,
    (h.claim_status IN ('O', 'RO')) AS is_open,
    h.updated_ts AS source_updated_ts
FROM hdr h
LEFT JOIN txn ON txn.claim_no = h.claim_no
LEFT JOIN rsv ON rsv.claim_no = h.claim_no
LEFT JOIN cat
       ON cat.cat_cd = NULLIF(TRIM(h.catastrophe_cd), '')
      AND h.loss_dt BETWEEN cat.event_start_dt AND NVL(cat.event_end_dt, h.loss_dt)
WHERE h.rn = 1;
