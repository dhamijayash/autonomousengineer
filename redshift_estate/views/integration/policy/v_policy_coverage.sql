CREATE OR REPLACE VIEW integration_policy.v_policy_coverage AS
SELECT
    c.policy_no,
    UPPER(TRIM(c.coverage_cd)) AS coverage_cd,
    TRIM(c.coverage_desc) AS coverage_desc,
    NVL(c.limit_amt, 0) AS limit_amt,
    NVL(c.deductible_amt, 0) AS deductible_amt,
    ROUND(c.premium_amt * 365.0 / NULLIF(DATEDIFF(day, c.effective_dt, c.expiry_dt), 0), 2) AS annual_premium,
    c.effective_dt AS effective_date,
    c.expiry_dt AS expiry_date,
    DATEDIFF(day, c.effective_dt, c.expiry_dt) AS coverage_days
FROM (
    SELECT rc.*,
           ROW_NUMBER() OVER (PARTITION BY rc.policy_no, rc.coverage_cd ORDER BY rc._load_ts DESC) AS rn
    FROM ingestion_policy.raw_policy_coverage rc
) c
WHERE c.rn = 1;
