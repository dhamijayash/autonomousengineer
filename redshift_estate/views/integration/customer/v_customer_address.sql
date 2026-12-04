CREATE OR REPLACE VIEW integration_customer.v_customer_address AS
SELECT
    d.address_id,
    d.party_id,
    DECODE(UPPER(d.address_type), 'RES', 'RESIDENTIAL', 'POS', 'POSTAL', 'BUS', 'BUSINESS',
           'RSK', 'RISK_LOC', 'OTHER')::VARCHAR(12) AS address_type,
    TRIM(d.line1) || NVL(', ' || NULLIF(TRIM(d.line2), ''), '') AS address_line,
    INITCAP(TRIM(d.city)) AS city,
    UPPER(d.state_cd) AS state_cd,
    LPAD(TRIM(d.postcode), 4, '0') AS postcode,
    NVL(UPPER(d.country_cd), 'AU') AS country_cd,
    (d.is_primary = 'Y') AS is_primary,
    TO_DATE(d.effective_dt, 'YYYY-MM-DD') AS effective_date
FROM (
    SELECT a.*,
           ROW_NUMBER() OVER (PARTITION BY a.address_id ORDER BY a.effective_dt DESC, a._load_ts DESC) AS rn
    FROM ingestion_customer.raw_party_address a
) d
WHERE d.rn = 1;
