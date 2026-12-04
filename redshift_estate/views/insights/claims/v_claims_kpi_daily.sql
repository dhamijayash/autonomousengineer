CREATE OR REPLACE VIEW insights_claims.v_claims_kpi_daily AS
SELECT
    c.reported_date AS kpi_date,
    NVL(dp.product_line, 'Unknown') AS product_line,
    c.loss_state_cd,
    COUNT(*) AS new_claims,
    SUM(CASE WHEN c.claim_status = 'CLOSED' THEN 1 ELSE 0 END) AS closed_claims,
    SUM(CASE WHEN c.is_open THEN 1 ELSE 0 END) AS open_claims,
    SUM(c.total_paid) AS paid_amt,
    SUM(c.total_incurred) AS incurred_amt,
    ROUND(AVG(c.report_lag_days::NUMERIC(9, 2)), 2) AS avg_report_lag_days,
    ROUND(SUM(CASE WHEN c.is_catastrophe THEN 1 ELSE 0 END)::NUMERIC(18, 4) / COUNT(*), 4) AS cat_claim_pct
FROM integration_claims.claim c
LEFT JOIN integration_policy.dim_policy dp
       ON dp.policy_no = c.policy_no AND dp.is_current = TRUE
GROUP BY 1, 2, 3;
