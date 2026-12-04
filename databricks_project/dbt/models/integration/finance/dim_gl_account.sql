-- Migrated from Redshift integration_finance.dim_gl_account (view integration_finance.v_dim_gl_account; load: full_refresh)
{{ config(
    materialized='table'
) }}

SELECT
    account_cd,
    account_name,
    account_type,
    parent_account_cd,
    account_level,
    account_path,
    is_active,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
WITH RECURSIVE src(account_cd, account_name, account_type, parent_account_cd, is_active) AS (
  SELECT
    x.account_cd,
    x.account_name,
    x.account_type,
    NULLIF(TRIM(x.parent_account_cd), ''),
    x.is_active
  FROM (
    SELECT
      a.*,
      ROW_NUMBER() OVER (PARTITION BY a.account_cd ORDER BY a._load_ts DESC NULLS FIRST) AS rn
    FROM {{ source('ingestion_finance', 'raw_gl_account') }} AS a
  ) AS x
  WHERE
    x.rn = 1
), hier(account_cd, account_level, account_path) AS (
  SELECT
    s.account_cd,
    1,
    CAST(s.account_cd AS STRING)
  FROM src AS s
  WHERE
    s.parent_account_cd IS NULL
  UNION ALL
  SELECT
    s.account_cd,
    h.account_level + 1,
    CAST(h.account_path || ' > ' || s.account_cd AS STRING)
  FROM src AS s
  JOIN hier AS h
    ON s.parent_account_cd = h.account_cd
  WHERE
    h.account_level < 10
)
SELECT
  s.account_cd,
  INITCAP(TRIM(s.account_name)) AS account_name,
  UPPER(s.account_type) AS account_type,
  s.parent_account_cd,
  h.account_level,
  h.account_path,
  (
    s.is_active = 'Y'
  ) AS is_active
FROM src AS s
LEFT JOIN hier AS h
  ON h.account_cd = s.account_cd
) AS src
