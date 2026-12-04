CREATE OR REPLACE VIEW insights_corporate.v_headcount_by_unit AS
WITH params AS (
    SELECT TRUNC(GETDATE()) AS snapshot_date,
           etl_control.f_fiscal_year_start(TRUNC(GETDATE())) AS fy_start
),
agg AS (
    SELECT p.snapshot_date,
           ou.division,
           ou.org_unit_name,
           SUM(CASE WHEN e.is_active THEN 1 ELSE 0 END) AS active_headcount,
           SUM(CASE WHEN e.hire_date >= p.fy_start THEN 1 ELSE 0 END) AS new_hires_ytd,
           SUM(CASE WHEN e.termination_date BETWEEN p.fy_start AND p.snapshot_date THEN 1 ELSE 0 END) AS leavers_ytd,
           ROUND(AVG(CASE WHEN e.is_active THEN e.tenure_years END), 2) AS avg_tenure_years
    FROM integration_corporate.dim_employee e
    JOIN integration_corporate.dim_org_unit ou ON ou.org_unit_id = e.org_unit_id
    CROSS JOIN params p
    GROUP BY p.snapshot_date, ou.division, ou.org_unit_name
)
SELECT
    snapshot_date,
    division,
    org_unit_name,
    active_headcount,
    new_hires_ytd,
    leavers_ytd,
    ROUND(leavers_ytd::NUMERIC(18, 4) / NULLIF(active_headcount, 0) * 100, 4) AS attrition_rate_pct,
    avg_tenure_years
FROM agg;
