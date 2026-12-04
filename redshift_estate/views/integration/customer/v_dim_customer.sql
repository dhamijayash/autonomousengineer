/* Transform view feeding SCD2 load of integration_customer.dim_customer
   (see procedures/integration/customer/sp_load_dim_customer.sql). */
CREATE OR REPLACE VIEW integration_customer.v_dim_customer AS
WITH party_dedup AS (
    SELECT p.*,
           ROW_NUMBER() OVER (PARTITION BY p.party_id
                              ORDER BY p.updated_dt::TIMESTAMP DESC, p._load_ts DESC) AS rn
    FROM ingestion_customer.raw_party p
    WHERE p.party_id IS NOT NULL
),
primary_address AS (
    SELECT a.party_id,
           a.state_cd,
           a.postcode,
           ROW_NUMBER() OVER (PARTITION BY a.party_id ORDER BY a.effective_dt DESC, a._load_ts DESC) AS rn
    FROM ingestion_customer.raw_party_address a
    WHERE a.is_primary = 'Y'
),
consent AS (
    SELECT c.party_id,
           BOOL_OR(c.consent_flag = 'Y') AS marketing_consent
    FROM ingestion_customer.raw_party_consent c
    WHERE c.channel IN ('EMAIL', 'SMS', 'POST')
    GROUP BY c.party_id
),
base AS (
    SELECT p.party_id,
           p.party_type AS party_type_cd,
           p.first_name,
           p.last_name,
           p.org_name,
           CASE WHEN REGEXP_INSTR(p.date_of_birth, '^[0-9]{4}-[0-9]{2}-[0-9]{2}$') > 0
                THEN TO_DATE(p.date_of_birth, 'YYYY-MM-DD') END AS dob,
           p.gender,
           p.email,
           p.phone,
           p.status_cd,
           a.state_cd,
           a.postcode,
           c.marketing_consent
    FROM party_dedup p
    LEFT JOIN primary_address a ON a.party_id = p.party_id AND a.rn = 1
    LEFT JOIN consent c ON c.party_id = p.party_id
    WHERE p.rn = 1
)
SELECT
    party_id,
    DECODE(party_type_cd, 'IND', 'INDIVIDUAL', 'ORG', 'ORGANISATION', 'UNKNOWN')::VARCHAR(12) AS party_type,
    CASE WHEN party_type_cd = 'ORG' THEN TRIM(org_name)
         ELSE INITCAP(TRIM(NVL(first_name, '')) || ' ' || TRIM(NVL(last_name, '')))
    END AS full_name,
    dob AS date_of_birth,
    CASE
        WHEN party_type_cd = 'ORG' OR dob IS NULL THEN 'N/A'
        WHEN DATEDIFF(year, dob, GETDATE()) < 25 THEN '18-24'
        WHEN DATEDIFF(year, dob, GETDATE()) < 35 THEN '25-34'
        WHEN DATEDIFF(year, dob, GETDATE()) < 50 THEN '35-49'
        WHEN DATEDIFF(year, dob, GETDATE()) < 65 THEN '50-64'
        ELSE '65+'
    END AS age_band,
    UPPER(NVL(gender, 'U')) AS gender,
    LOWER(TRIM(email)) AS email,
    REGEXP_REPLACE(phone, '[^0-9+]', '') AS phone,
    UPPER(state_cd) AS primary_state_cd,
    postcode AS primary_postcode,
    NVL(marketing_consent, FALSE) AS marketing_consent,
    DECODE(status_cd, 'A', 'ACTIVE', 'I', 'INACTIVE', 'D', 'DECEASED', 'UNKNOWN') AS customer_status,
    MD5(NVL(party_type_cd, '') || '|' || NVL(first_name, '') || '|' || NVL(last_name, '') || '|'
        || NVL(org_name, '') || '|' || NVL(dob::VARCHAR, '') || '|' || NVL(email, '') || '|'
        || NVL(phone, '') || '|' || NVL(state_cd, '') || '|' || NVL(postcode, '') || '|'
        || NVL(status_cd, '') || '|' || DECODE(marketing_consent, TRUE, 'Y', 'N')) AS row_hash
FROM base;
