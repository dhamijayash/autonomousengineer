-- Migrated from Redshift integration_customer.dim_broker (view integration_customer.v_dim_broker; load: full_refresh)
{{ config(
    materialized='table'
) }}

SELECT
    broker_id,
    broker_name,
    licence_no,
    agency_cd,
    region_cd,
    commission_tier,
    is_active,
    onboard_date,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
SELECT
  b.broker_id,
  INITCAP(TRIM(b.broker_name)) AS broker_name,
  UPPER(TRIM(b.licence_no)) AS licence_no,
  UPPER(b.agency_cd) AS agency_cd,
  UPPER(b.region_cd) AS region_cd,
  CAST(NULLIF(TRIM(b.commission_tier), '') AS SMALLINT) AS commission_tier,
  (
    b.active_flag = 'Y'
  ) AS is_active,
  TO_DATE(b.onboard_dt, 'd/M/yyyy') AS onboard_date
FROM (
  SELECT
    rb.*,
    ROW_NUMBER() OVER (PARTITION BY rb.broker_id ORDER BY rb._load_ts DESC NULLS FIRST) AS rn
  FROM {{ source('ingestion_customer', 'raw_broker') }} AS rb
) AS b
WHERE
  b.rn = 1
) AS src
