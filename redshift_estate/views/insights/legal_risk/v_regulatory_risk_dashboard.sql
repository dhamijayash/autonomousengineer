CREATE OR REPLACE VIEW insights_legal_risk.v_regulatory_risk_dashboard AS
WITH params AS (
    SELECT TRUNC(GETDATE()) AS as_of_date,
           etl_control.f_fiscal_year_start(TRUNC(GETDATE())) AS fy_start
),
risk AS (
    SELECT division,
           SUM(CASE WHEN risk_rating IN ('HIGH', 'EXTREME') THEN 1 ELSE 0 END) AS high_risks,
           SUM(CASE WHEN is_overdue_review THEN 1 ELSE 0 END) AS overdue_reviews
    FROM integration_legal_risk.risk_register
    GROUP BY division
),
brch AS (
    SELECT b.division,
           SUM(CASE WHEN b.is_open THEN 1 ELSE 0 END) AS open_breaches,
           SUM(CASE WHEN b.is_late_report AND b.identified_date >= p.fy_start THEN 1 ELSE 0 END) AS late_reports_ytd,
           SUM(CASE WHEN b.identified_date >= p.fy_start THEN b.remediation_cost ELSE 0 END) AS remediation_cost_ytd
    FROM integration_legal_risk.regulatory_breach b
    CROSS JOIN params p
    GROUP BY b.division
),
divisions AS (
    SELECT division FROM risk
    UNION
    SELECT division FROM brch
)
SELECT
    p.as_of_date,
    d.division,
    NVL(r.high_risks, 0) AS high_risks,
    NVL(r.overdue_reviews, 0) AS overdue_reviews,
    NVL(b.open_breaches, 0) AS open_breaches,
    NVL(b.late_reports_ytd, 0) AS late_reports_ytd,
    NVL(b.remediation_cost_ytd, 0) AS remediation_cost_ytd
FROM divisions d
CROSS JOIN params p
LEFT JOIN risk r ON r.division = d.division
LEFT JOIN brch b ON b.division = d.division;
