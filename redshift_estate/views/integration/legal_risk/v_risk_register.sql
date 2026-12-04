CREATE OR REPLACE VIEW integration_legal_risk.v_risk_register AS
SELECT
    r.risk_id,
    TRIM(r.risk_title) AS risk_title,
    UPPER(r.risk_category) AS risk_category,
    r.org_unit_id,
    NVL(ou.division, 'Unassigned') AS division,
    (r.inherent_likelihood * r.inherent_impact)::SMALLINT AS inherent_score,
    (r.residual_likelihood * r.residual_impact)::SMALLINT AS residual_score,
    CASE
        WHEN r.residual_likelihood * r.residual_impact >= 20 THEN 'EXTREME'
        WHEN r.residual_likelihood * r.residual_impact >= 12 THEN 'HIGH'
        WHEN r.residual_likelihood * r.residual_impact >= 6 THEN 'MEDIUM'
        ELSE 'LOW'
    END AS risk_rating,
    UPPER(r.control_effectiveness) AS control_effectiveness,
    r.owner_employee_id,
    emp.full_name AS owner_name,
    r.review_dt AS review_date,
    (r.review_dt < DATEADD(month, -12, TRUNC(GETDATE()))) AS is_overdue_review
FROM (
    SELECT rr.*,
           ROW_NUMBER() OVER (PARTITION BY rr.risk_id ORDER BY rr._load_ts DESC) AS rn
    FROM ingestion_legal_risk.raw_risk_register rr
) r
LEFT JOIN integration_corporate.dim_org_unit ou ON ou.org_unit_id = r.org_unit_id
LEFT JOIN integration_corporate.dim_employee emp ON emp.employee_id = r.owner_employee_id
WHERE r.rn = 1;
