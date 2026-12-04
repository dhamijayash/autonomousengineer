CREATE OR REPLACE VIEW insights_claims.v_claims_loss_triangle AS
WITH paid AS (
    SELECT NVL(dp.product_line, 'Unknown') AS product_line,
           DATE_PART(year, c.loss_date)::INTEGER AS accident_year,
           DATEDIFF(month, DATE_TRUNC('year', c.loss_date), ct.txn_date) + 1 AS development_month,
           SUM(ct.paid_amt) AS incremental_paid
    FROM integration_claims.claim_transaction ct
    JOIN integration_claims.claim c ON c.claim_no = ct.claim_no
    LEFT JOIN integration_policy.dim_policy dp
           ON dp.policy_no = c.policy_no AND dp.is_current = TRUE
    WHERE ct.txn_type = 'PAYMENT'
    GROUP BY 1, 2, 3
)
SELECT
    product_line,
    accident_year,
    development_month,
    incremental_paid,
    SUM(incremental_paid) OVER (PARTITION BY product_line, accident_year
                                ORDER BY development_month
                                ROWS UNBOUNDED PRECEDING) AS cumulative_paid
FROM paid;
