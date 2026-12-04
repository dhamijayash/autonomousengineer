CREATE OR REPLACE VIEW insights_customer.v_customer_360 AS
WITH pol AS (
    SELECT dp.party_id,
           COUNT(DISTINCT CASE WHEN dp.policy_status = 'IN_FORCE' THEN dp.policy_no END) AS active_policy_count,
           MIN(dp.inception_date) AS first_inception_date
    FROM integration_policy.dim_policy dp
    WHERE dp.is_current = TRUE
    GROUP BY dp.party_id
),
prem AS (
    SELECT dp.party_id,
           SUM(pt.gross_written_premium) AS total_written_premium
    FROM integration_policy.premium_transaction pt
    JOIN integration_policy.dim_policy dp
      ON dp.policy_no = pt.policy_no AND dp.is_current = TRUE
    GROUP BY dp.party_id
),
clm AS (
    SELECT dp.party_id,
           SUM(CASE WHEN c.is_open THEN 1 ELSE 0 END) AS open_claim_count,
           SUM(c.total_incurred) AS total_claims_incurred
    FROM integration_claims.claim c
    JOIN integration_policy.dim_policy dp
      ON dp.policy_no = c.policy_no AND dp.is_current = TRUE
    GROUP BY dp.party_id
)
SELECT
    dc.party_id,
    dc.full_name,
    dc.age_band,
    dc.primary_state_cd,
    NVL(pol.active_policy_count, 0) AS active_policy_count,
    NVL(prem.total_written_premium, 0) AS total_written_premium,
    NVL(clm.open_claim_count, 0) AS open_claim_count,
    NVL(clm.total_claims_incurred, 0) AS total_claims_incurred,
    ROUND(NVL(clm.total_claims_incurred, 0) / NULLIF(prem.total_written_premium, 0), 4) AS lifetime_loss_ratio,
    DATEDIFF(year, pol.first_inception_date, GETDATE()) AS tenure_years,
    CASE
        WHEN NVL(prem.total_written_premium, 0) >= 10000 AND NVL(pol.active_policy_count, 0) >= 3 THEN 'PLATINUM'
        WHEN NVL(prem.total_written_premium, 0) >= 5000 THEN 'GOLD'
        WHEN NVL(pol.active_policy_count, 0) >= 1 THEN 'STANDARD'
        ELSE 'LAPSED'
    END AS customer_segment,
    TRUNC(GETDATE()) AS as_of_date
FROM integration_customer.dim_customer dc
LEFT JOIN pol ON pol.party_id = dc.party_id
LEFT JOIN prem ON prem.party_id = dc.party_id
LEFT JOIN clm ON clm.party_id = dc.party_id
WHERE dc.is_current = TRUE;
