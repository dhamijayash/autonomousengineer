CREATE OR REPLACE VIEW insights_policy.v_policy_inforce_snapshot AS
SELECT
    TRUNC(GETDATE()) AS snapshot_date,
    dp.product_line,
    dp.state_cd,
    COUNT(*) AS inforce_count,
    SUM(dp.sum_insured) AS total_sum_insured,
    ROUND(AVG(dp.policy_term_months::NUMERIC(9, 2)), 2) AS avg_term_months
FROM integration_policy.dim_policy dp
WHERE dp.is_current = TRUE
  AND dp.policy_status = 'IN_FORCE'
  AND TRUNC(GETDATE()) BETWEEN dp.inception_date AND dp.expiry_date
GROUP BY 1, 2, 3;
