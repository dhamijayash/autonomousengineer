CREATE OR REPLACE VIEW integration_legal_risk.v_litigation_case AS
SELECT
    l.case_id,
    l.claim_no,
    UPPER(l.case_type) AS case_type,
    l.filed_dt AS filed_date,
    UPPER(l.case_status) AS case_status,
    (UPPER(l.case_status) NOT IN ('SETTLED', 'DISMISSED', 'CLOSED')) AS is_open,
    NVL(l.estimated_exposure, 0) AS estimated_exposure,
    NVL(l.settled_amt, 0) AS settled_amt,
    DATEDIFF(day, l.filed_dt, NVL(l.closed_dt, TRUNC(GETDATE()))) AS days_open,
    TRIM(l.defence_firm) AS defence_firm
FROM (
    SELECT rl.*,
           ROW_NUMBER() OVER (PARTITION BY rl.case_id ORDER BY rl._load_ts DESC) AS rn
    FROM ingestion_legal_risk.raw_litigation_case rl
) l
WHERE l.rn = 1;
