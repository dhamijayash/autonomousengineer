CREATE OR REPLACE VIEW insights_finance.v_loss_ratio_monthly AS
WITH prem AS (
    SELECT pt.accounting_period, dp.product_line, SUM(pt.gross_written_premium) AS gwp
    FROM integration_policy.premium_transaction pt
    JOIN integration_policy.dim_policy dp ON dp.policy_no = pt.policy_no AND dp.is_current = TRUE
    GROUP BY 1, 2
),
clm AS (
    SELECT ct.accounting_period, dp.product_line,
           SUM(ct.paid_amt + ct.reserve_movement_amt - ct.recovery_amt) AS gross_incurred
    FROM integration_claims.claim_transaction ct
    JOIN integration_claims.claim c ON c.claim_no = ct.claim_no
    JOIN integration_policy.dim_policy dp ON dp.policy_no = c.policy_no AND dp.is_current = TRUE
    GROUP BY 1, 2
),
ri AS (
    SELECT accounting_period, product_line,
           SUM(ceded_premium) AS ceded_premium,
           SUM(ceded_claims) AS ceded_claims
    FROM integration_finance.reinsurance_cession
    GROUP BY 1, 2
),
keys AS (
    SELECT accounting_period, product_line FROM prem
    UNION
    SELECT accounting_period, product_line FROM clm
)
SELECT
    k.accounting_period,
    k.product_line,
    NVL(p.gwp, 0) AS gross_written_premium,
    NVL(c.gross_incurred, 0) AS gross_incurred,
    NVL(ri.ceded_premium, 0) AS ceded_premium,
    NVL(ri.ceded_claims, 0) AS ceded_claims,
    NVL(p.gwp, 0) - NVL(ri.ceded_premium, 0) AS net_premium,
    NVL(c.gross_incurred, 0) - NVL(ri.ceded_claims, 0) AS net_incurred,
    ROUND(NVL(c.gross_incurred, 0) / NULLIF(p.gwp, 0), 4) AS gross_loss_ratio,
    ROUND((NVL(c.gross_incurred, 0) - NVL(ri.ceded_claims, 0))
          / NULLIF(NVL(p.gwp, 0) - NVL(ri.ceded_premium, 0), 0), 4) AS net_loss_ratio
FROM keys k
LEFT JOIN prem p ON p.accounting_period = k.accounting_period AND p.product_line = k.product_line
LEFT JOIN clm c ON c.accounting_period = k.accounting_period AND c.product_line = k.product_line
LEFT JOIN ri ON ri.accounting_period = k.accounting_period AND ri.product_line = k.product_line;
