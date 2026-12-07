-- Migrated from Redshift integration_customer.customer_address (view integration_customer.v_customer_address; load: full_refresh)
{{ config(
    materialized='table',
    liquid_clustered_by=['party_id']
) }}

SELECT
    address_id,
    party_id,
    address_type,
    address_line,
    city,
    state_cd,
    postcode,
    country_cd,
    is_primary,
    effective_date,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
SELECT
  d.address_id,
  d.party_id,
  CAST(CASE
    WHEN UPPER(d.address_type) = 'RES'
    THEN 'RESIDENTIAL'
    WHEN UPPER(d.address_type) = 'POS'
    THEN 'POSTAL'
    WHEN UPPER(d.address_type) = 'BUS'
    THEN 'BUSINESS'
    WHEN UPPER(d.address_type) = 'RSK'
    THEN 'RISK_LOC'
    ELSE 'OTHER'
  END AS STRING) AS address_type,
  TRIM(d.line1) || COALESCE(', ' || NULLIF(TRIM(d.line2), ''), '') AS address_line,
  INITCAP(TRIM(d.city)) AS city,
  UPPER(d.state_cd) AS state_cd,
  LPAD(TRIM(d.postcode), 4, '0') AS postcode,
  COALESCE(UPPER(d.country_cd), 'AU') AS country_cd,
  (
    d.is_primary = 'Y'
  ) AS is_primary,
  TO_DATE(d.effective_dt, 'yyyy-M-d') AS effective_date
FROM (
  SELECT
    a.*,
    ROW_NUMBER() OVER (
      PARTITION BY a.address_id
      ORDER BY a.effective_dt DESC NULLS FIRST, a._load_ts DESC NULLS FIRST
    ) AS rn
  FROM {{ source('ingestion_customer', 'raw_party_address') }} AS a
) AS d
WHERE
  d.rn = 1
) AS src
