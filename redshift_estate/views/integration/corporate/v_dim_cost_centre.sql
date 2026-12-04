CREATE OR REPLACE VIEW integration_corporate.v_dim_cost_centre AS
WITH cc AS (
    SELECT c.*,
           ROW_NUMBER() OVER (PARTITION BY c.cost_centre_cd ORDER BY c._load_ts DESC) AS rn
    FROM ingestion_corporate.raw_cost_centre c
),
ou AS (
    SELECT DISTINCT org_unit_id, division
    FROM ingestion_corporate.raw_org_unit
)
SELECT
    cc.cost_centre_cd,
    TRIM(cc.cost_centre_name) AS cost_centre_name,
    cc.org_unit_id,
    NVL(ou.division, 'Unassigned') AS division,
    NVL(cc.annual_budget, 0) AS annual_budget,
    ROUND(NVL(cc.annual_budget, 0) / 12, 2) AS monthly_budget
FROM cc
LEFT JOIN ou ON ou.org_unit_id = cc.org_unit_id
WHERE cc.rn = 1;
