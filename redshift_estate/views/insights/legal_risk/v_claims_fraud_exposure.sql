CREATE OR REPLACE VIEW insights_legal_risk.v_claims_fraud_exposure AS
WITH fa AS (
    SELECT claim_no,
           COUNT(*) AS alerts,
           BOOL_OR(is_confirmed_fraud) AS confirmed
    FROM integration_legal_risk.fraud_alert
    GROUP BY claim_no
),
lit AS (
    SELECT claim_no,
           SUM(estimated_exposure) AS exposure
    FROM integration_legal_risk.litigation_case
    WHERE is_open = TRUE
    GROUP BY claim_no
)
SELECT
    DATE_TRUNC('month', c.reported_date)::DATE AS month_start,
    NVL(dp.product_line, 'Unknown') AS product_line,
    c.loss_cause,
    COUNT(*) AS claims_reported,
    SUM(NVL(fa.alerts, 0)) AS alerts_raised,
    SUM(CASE WHEN fa.confirmed THEN 1 ELSE 0 END) AS confirmed_fraud,
    ROUND(SUM(CASE WHEN fa.confirmed THEN 1 ELSE 0 END)::NUMERIC(18, 4) / COUNT(*) * 100, 4) AS fraud_rate_pct,
    SUM(CASE WHEN fa.confirmed THEN c.total_incurred ELSE 0 END) AS confirmed_fraud_incurred,
    SUM(CASE WHEN lit.claim_no IS NOT NULL THEN 1 ELSE 0 END) AS litigated_claims,
    SUM(NVL(lit.exposure, 0)) AS litigation_exposure
FROM integration_claims.claim c
LEFT JOIN integration_policy.dim_policy dp ON dp.policy_no = c.policy_no AND dp.is_current = TRUE
LEFT JOIN fa ON fa.claim_no = c.claim_no
LEFT JOIN lit ON lit.claim_no = c.claim_no
GROUP BY 1, 2, 3;
