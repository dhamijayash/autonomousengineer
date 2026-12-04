-- Migrated from Redshift insights_legal_risk.regulatory_risk_dashboard (view insights_legal_risk.v_regulatory_risk_dashboard; load: delete_insert)
{{ config(
    materialized='incremental',
    incremental_strategy='insert_overwrite',
    partition_by=['as_of_date']
) }}

SELECT
    as_of_date,
    division,
    high_risks,
    overdue_reviews,
    open_breaches,
    late_reports_ytd,
    remediation_cost_ytd,
    CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT) AS _batch_id,
    CURRENT_TIMESTAMP() AS _load_ts
FROM (
WITH params AS (
  SELECT
    CAST(CURRENT_TIMESTAMP() AS DATE) AS as_of_date,
    {{ f_fiscal_year_start('CAST(CURRENT_TIMESTAMP() AS DATE)') }} AS fy_start
), risk AS (
  SELECT
    division,
    SUM(CASE WHEN risk_rating IN ('HIGH', 'EXTREME') THEN 1 ELSE 0 END) AS high_risks,
    SUM(CASE WHEN is_overdue_review THEN 1 ELSE 0 END) AS overdue_reviews
  FROM {{ ref('risk_register') }}
  GROUP BY
    division
), brch AS (
  SELECT
    b.division,
    SUM(CASE WHEN b.is_open THEN 1 ELSE 0 END) AS open_breaches,
    SUM(CASE WHEN b.is_late_report AND b.identified_date >= p.fy_start THEN 1 ELSE 0 END) AS late_reports_ytd,
    SUM(CASE WHEN b.identified_date >= p.fy_start THEN b.remediation_cost ELSE 0 END) AS remediation_cost_ytd
  FROM {{ ref('regulatory_breach') }} AS b
  CROSS JOIN params AS p
  GROUP BY
    b.division
), divisions AS (
  SELECT
    division
  FROM risk
  UNION
  SELECT
    division
  FROM brch
)
SELECT
  p.as_of_date,
  d.division,
  COALESCE(r.high_risks, 0) AS high_risks,
  COALESCE(r.overdue_reviews, 0) AS overdue_reviews,
  COALESCE(b.open_breaches, 0) AS open_breaches,
  COALESCE(b.late_reports_ytd, 0) AS late_reports_ytd,
  COALESCE(b.remediation_cost_ytd, 0) AS remediation_cost_ytd
FROM divisions AS d
CROSS JOIN params AS p
LEFT JOIN risk AS r
  ON r.division = d.division
LEFT JOIN brch AS b
  ON b.division = d.division
) AS src
