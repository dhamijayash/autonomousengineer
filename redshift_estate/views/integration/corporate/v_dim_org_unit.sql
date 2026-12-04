CREATE OR REPLACE VIEW integration_corporate.v_dim_org_unit AS
WITH RECURSIVE
src (org_unit_id, org_unit_name, parent_org_unit_id, division) AS (
    SELECT x.org_unit_id, x.org_unit_name, NULLIF(TRIM(x.parent_org_unit_id), ''), x.division
    FROM (
        SELECT o.*,
               ROW_NUMBER() OVER (PARTITION BY o.org_unit_id ORDER BY o._load_ts DESC) AS rn
        FROM ingestion_corporate.raw_org_unit o
    ) x
    WHERE x.rn = 1
),
tree (org_unit_id, org_level, org_path) AS (
    SELECT s.org_unit_id, 1, CAST(s.org_unit_name AS VARCHAR(2048))
    FROM src s
    WHERE s.parent_org_unit_id IS NULL
    UNION ALL
    SELECT s.org_unit_id, t.org_level + 1, CAST(t.org_path || ' / ' || s.org_unit_name AS VARCHAR(2048))
    FROM src s
    JOIN tree t ON s.parent_org_unit_id = t.org_unit_id
    WHERE t.org_level < 12
)
SELECT
    s.org_unit_id,
    TRIM(s.org_unit_name) AS org_unit_name,
    s.parent_org_unit_id,
    NVL(s.division, 'Unassigned') AS division,
    t.org_level,
    t.org_path
FROM src s
LEFT JOIN tree t ON t.org_unit_id = s.org_unit_id;
