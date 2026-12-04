CREATE OR REPLACE VIEW integration_finance.v_reinsurance_cession AS
WITH treaty AS (
    SELECT DISTINCT treaty_id, treaty_type, reinsurer_name, product_cd, cession_pct,
                    retention_amt, limit_amt, start_dt, end_dt
    FROM ingestion_finance.raw_reinsurance_treaty
),
prem AS (
    SELECT dp.product_cd, dp.product_line, pt.accounting_period, pt.txn_date, pt.gross_written_premium
    FROM integration_policy.premium_transaction pt
    JOIN integration_policy.dim_policy dp ON dp.policy_no = pt.policy_no AND dp.is_current = TRUE
),
clm AS (
    SELECT dp.product_cd, dp.product_line, ct.accounting_period, ct.txn_date, ct.claim_no,
           ct.paid_amt, c.total_incurred
    FROM integration_claims.claim_transaction ct
    JOIN integration_claims.claim c ON c.claim_no = ct.claim_no
    JOIN integration_policy.dim_policy dp ON dp.policy_no = c.policy_no AND dp.is_current = TRUE
    WHERE ct.paid_amt <> 0
),
ceded_prem AS (
    SELECT t.treaty_id, p.product_line, p.accounting_period,
           SUM(p.gross_written_premium * t.cession_pct / 100) AS ceded_premium
    FROM treaty t
    JOIN prem p ON p.product_cd = t.product_cd AND p.txn_date BETWEEN t.start_dt AND t.end_dt
    GROUP BY 1, 2, 3
),
ceded_clm AS (
    SELECT t.treaty_id, c.product_line, c.accounting_period,
           SUM(CASE
                   WHEN t.treaty_type = 'QS' THEN c.paid_amt * t.cession_pct / 100
                   WHEN t.treaty_type = 'XOL' AND c.total_incurred > t.retention_amt
                       THEN c.paid_amt * LEAST(c.total_incurred - t.retention_amt, t.limit_amt)
                            / NULLIF(c.total_incurred, 0)
                   ELSE 0
               END) AS ceded_claims
    FROM treaty t
    JOIN clm c ON c.product_cd = t.product_cd AND c.txn_date BETWEEN t.start_dt AND t.end_dt
    GROUP BY 1, 2, 3
)
SELECT
    t.treaty_id,
    t.treaty_type,
    t.reinsurer_name,
    COALESCE(cp.product_line, cc.product_line) AS product_line,
    COALESCE(cp.accounting_period, cc.accounting_period) AS accounting_period,
    ROUND(NVL(cp.ceded_premium, 0), 2) AS ceded_premium,
    ROUND(NVL(cc.ceded_claims, 0), 2) AS ceded_claims
FROM ceded_prem cp
FULL OUTER JOIN ceded_clm cc
     ON cc.treaty_id = cp.treaty_id
    AND cc.product_line = cp.product_line
    AND cc.accounting_period = cp.accounting_period
JOIN treaty t ON t.treaty_id = COALESCE(cp.treaty_id, cc.treaty_id);
