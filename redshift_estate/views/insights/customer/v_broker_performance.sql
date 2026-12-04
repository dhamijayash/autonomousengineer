CREATE OR REPLACE VIEW insights_customer.v_broker_performance AS
WITH prem AS (
    SELECT dp.broker_id,
           DATE_TRUNC('month', pt.txn_date)::DATE AS month_start,
           COUNT(DISTINCT CASE WHEN pt.txn_type = 'NEW_BUSINESS' THEN pt.policy_no END) AS new_policies,
           SUM(pt.gross_written_premium) AS gross_written_premium
    FROM integration_policy.premium_transaction pt
    JOIN integration_policy.dim_policy dp
      ON dp.policy_no = pt.policy_no AND dp.is_current = TRUE
    WHERE dp.channel = 'BROKER'
    GROUP BY 1, 2
),
clm AS (
    SELECT dp.broker_id,
           DATE_TRUNC('month', c.reported_date)::DATE AS month_start,
           SUM(c.total_incurred) AS claims_incurred
    FROM integration_claims.claim c
    JOIN integration_policy.dim_policy dp
      ON dp.policy_no = c.policy_no AND dp.is_current = TRUE
    WHERE dp.channel = 'BROKER'
    GROUP BY 1, 2
)
SELECT
    b.broker_id,
    b.broker_name,
    b.region_cd,
    p.month_start,
    p.new_policies,
    p.gross_written_premium,
    NVL(c.claims_incurred, 0) AS claims_incurred,
    ROUND(NVL(c.claims_incurred, 0) / NULLIF(p.gross_written_premium, 0), 4) AS loss_ratio,
    RANK() OVER (PARTITION BY b.region_cd, p.month_start ORDER BY p.gross_written_premium DESC) AS rank_in_region
FROM prem p
JOIN integration_customer.dim_broker b ON b.broker_id = p.broker_id
LEFT JOIN clm c ON c.broker_id = p.broker_id AND c.month_start = p.month_start;
