CREATE OR REPLACE VIEW integration_legal_risk.v_regulatory_breach AS
SELECT
    b.breach_id,
    UPPER(b.regulator) AS regulator,
    b.breach_type,
    b.identified_dt AS identified_date,
    b.reported_dt AS reported_date,
    DATEDIFF(day, b.identified_dt, NVL(b.reported_dt, TRUNC(GETDATE()))) AS days_to_report,
    (DATEDIFF(day, b.identified_dt, NVL(b.reported_dt, TRUNC(GETDATE())))
        > DECODE(UPPER(b.regulator), 'APRA', 10, 'ASIC', 30, 'OAIC', 30, 30)) AS is_late_report,
    UPPER(b.severity) AS severity,
    UPPER(b.breach_status) AS breach_status,
    (UPPER(b.breach_status) NOT IN ('CLOSED', 'REMEDIATED')) AS is_open,
    NVL(b.remediation_cost, 0) AS remediation_cost,
    NVL(ou.division, 'Unassigned') AS division
FROM (
    SELECT rb.*,
           ROW_NUMBER() OVER (PARTITION BY rb.breach_id ORDER BY rb._load_ts DESC) AS rn
    FROM ingestion_legal_risk.raw_regulatory_breach rb
) b
LEFT JOIN integration_corporate.dim_org_unit ou ON ou.org_unit_id = b.org_unit_id
WHERE b.rn = 1;
