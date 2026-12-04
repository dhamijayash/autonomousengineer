{% snapshot snap_dim_customer %}
{{ config(target_schema='integration_customer', unique_key='party_id', strategy='check', check_cols=['row_hash'], file_format='delta') }}

WITH party_dedup AS (
  SELECT
    p.*,
    ROW_NUMBER() OVER (
      PARTITION BY p.party_id
      ORDER BY CAST(p.updated_dt AS TIMESTAMP) DESC NULLS FIRST, p._load_ts DESC NULLS FIRST
    ) AS rn
  FROM {{ source('ingestion_customer', 'raw_party') }} AS p
  WHERE
    NOT p.party_id IS NULL
), primary_address AS (
  SELECT
    a.party_id,
    a.state_cd,
    a.postcode,
    ROW_NUMBER() OVER (
      PARTITION BY a.party_id
      ORDER BY a.effective_dt DESC NULLS FIRST, a._load_ts DESC NULLS FIRST
    ) AS rn
  FROM {{ source('ingestion_customer', 'raw_party_address') }} AS a
  WHERE
    a.is_primary = 'Y'
), consent AS (
  SELECT
    c.party_id,
    BOOL_OR(c.consent_flag = 'Y') AS marketing_consent
  FROM {{ source('ingestion_customer', 'raw_party_consent') }} AS c
  WHERE
    c.channel IN ('EMAIL', 'SMS', 'POST')
  GROUP BY
    c.party_id
), base AS (
  SELECT
    p.party_id,
    p.party_type AS party_type_cd,
    p.first_name,
    p.last_name,
    p.org_name,
    CASE
      WHEN REGEXP_INSTR(p.date_of_birth, '^[0-9]{4}-[0-9]{2}-[0-9]{2}$') > 0
      THEN TO_DATE(p.date_of_birth, 'yyyy-M-d')
    END AS dob,
    p.gender,
    p.email,
    p.phone,
    p.status_cd,
    a.state_cd,
    a.postcode,
    c.marketing_consent
  FROM party_dedup AS p
  LEFT JOIN primary_address AS a
    ON a.party_id = p.party_id AND a.rn = 1
  LEFT JOIN consent AS c
    ON c.party_id = p.party_id
  WHERE
    p.rn = 1
)
SELECT
  party_id,
  CAST(CASE
    WHEN party_type_cd = 'IND'
    THEN 'INDIVIDUAL'
    WHEN party_type_cd = 'ORG'
    THEN 'ORGANISATION'
    ELSE 'UNKNOWN'
  END AS STRING) AS party_type,
  CASE
    WHEN party_type_cd = 'ORG'
    THEN TRIM(org_name)
    ELSE INITCAP(TRIM(COALESCE(first_name, '')) || ' ' || TRIM(COALESCE(last_name, '')))
  END AS full_name,
  dob AS date_of_birth,
  CASE
    WHEN party_type_cd = 'ORG' OR dob IS NULL
    THEN 'N/A'
    WHEN CAST(MONTHS_BETWEEN(CURRENT_TIMESTAMP(), dob) / 12 AS INT) < 25
    THEN '18-24'
    WHEN CAST(MONTHS_BETWEEN(CURRENT_TIMESTAMP(), dob) / 12 AS INT) < 35
    THEN '25-34'
    WHEN CAST(MONTHS_BETWEEN(CURRENT_TIMESTAMP(), dob) / 12 AS INT) < 50
    THEN '35-49'
    WHEN CAST(MONTHS_BETWEEN(CURRENT_TIMESTAMP(), dob) / 12 AS INT) < 65
    THEN '50-64'
    ELSE '65+'
  END AS age_band,
  UPPER(COALESCE(gender, 'U')) AS gender,
  LOWER(TRIM(email)) AS email,
  REGEXP_REPLACE(phone, '[^0-9+]', '') AS phone,
  UPPER(state_cd) AS primary_state_cd,
  postcode AS primary_postcode,
  COALESCE(marketing_consent, FALSE) AS marketing_consent,
  CASE
    WHEN status_cd = 'A'
    THEN 'ACTIVE'
    WHEN status_cd = 'I'
    THEN 'INACTIVE'
    WHEN status_cd = 'D'
    THEN 'DECEASED'
    ELSE 'UNKNOWN'
  END AS customer_status,
  MD5(
    COALESCE(party_type_cd, '') || '|' || COALESCE(first_name, '') || '|' || COALESCE(last_name, '') || '|' || COALESCE(org_name, '') || '|' || COALESCE(CAST(dob AS STRING), '') || '|' || COALESCE(email, '') || '|' || COALESCE(phone, '') || '|' || COALESCE(state_cd, '') || '|' || COALESCE(postcode, '') || '|' || COALESCE(status_cd, '') || '|' || CASE WHEN marketing_consent = TRUE THEN 'Y' ELSE 'N' END
  ) AS row_hash
FROM base

{% endsnapshot %}
