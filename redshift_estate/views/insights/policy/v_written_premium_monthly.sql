CREATE OR REPLACE VIEW insights_policy.v_written_premium_monthly AS
WITH monthly AS (
    SELECT pt.accounting_period,
           dp.product_line,
           dp.state_cd,
           dp.channel,
           COUNT(DISTINCT pt.policy_no) AS policy_count,
           SUM(pt.gross_written_premium) AS gross_written_premium,
           SUM(pt.net_premium) AS net_premium,
           SUM(pt.commission_amt) AS commission_amt
    FROM integration_policy.premium_transaction pt
    JOIN integration_policy.dim_policy dp
      ON dp.policy_no = pt.policy_no AND dp.is_current = TRUE
    GROUP BY 1, 2, 3, 4
)
SELECT
    accounting_period,
    product_line,
    state_cd,
    channel,
    policy_count,
    gross_written_premium,
    net_premium,
    commission_amt,
    ROUND(gross_written_premium / NULLIF(policy_count, 0), 2) AS avg_premium,
    ROUND((gross_written_premium
           - LAG(gross_written_premium, 12) OVER (PARTITION BY product_line, state_cd, channel ORDER BY accounting_period))
          / NULLIF(LAG(gross_written_premium, 12) OVER (PARTITION BY product_line, state_cd, channel ORDER BY accounting_period), 0)
          * 100, 4) AS gwp_yoy_growth_pct
FROM monthly;
