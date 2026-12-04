CREATE OR REPLACE VIEW integration_customer.v_dim_broker AS
SELECT
    b.broker_id,
    INITCAP(TRIM(b.broker_name)) AS broker_name,
    UPPER(TRIM(b.licence_no)) AS licence_no,
    UPPER(b.agency_cd) AS agency_cd,
    UPPER(b.region_cd) AS region_cd,
    NULLIF(TRIM(b.commission_tier), '')::SMALLINT AS commission_tier,
    (b.active_flag = 'Y') AS is_active,
    TO_DATE(b.onboard_dt, 'DD/MM/YYYY') AS onboard_date
FROM (
    SELECT rb.*,
           ROW_NUMBER() OVER (PARTITION BY rb.broker_id ORDER BY rb._load_ts DESC) AS rn
    FROM ingestion_customer.raw_broker rb
) b
WHERE b.rn = 1;
