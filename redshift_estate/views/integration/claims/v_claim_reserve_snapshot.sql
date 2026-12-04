CREATE OR REPLACE VIEW integration_claims.v_claim_reserve_snapshot AS
SELECT
    r.claim_no,
    r.valuation_dt AS valuation_date,
    SUM(CASE WHEN r.reserve_type = 'INDEM' THEN r.reserve_amt ELSE 0 END) AS indemnity_reserve,
    SUM(CASE WHEN r.reserve_type = 'EXP' THEN r.reserve_amt ELSE 0 END) AS expense_reserve,
    SUM(r.reserve_amt) AS total_reserve
FROM (
    SELECT DISTINCT claim_no, reserve_type, reserve_amt, valuation_dt
    FROM ingestion_claims.raw_claim_reserve
) r
GROUP BY r.claim_no, r.valuation_dt;
