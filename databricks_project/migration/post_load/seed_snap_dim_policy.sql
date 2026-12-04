-- Seeds dbt snapshot snap_dim_policy with Redshift SCD2 history so `dbt snapshot` continues it.
CREATE OR REPLACE TABLE ins_dwh.integration_policy.snap_dim_policy AS
SELECT
    policy_no,
    product_cd,
    product_line,
    party_id,
    broker_id,
    inception_date,
    expiry_date,
    policy_status,
    sum_insured,
    currency_cd,
    channel,
    state_cd,
    policy_term_months,
    endorsement_count,
    row_hash,
    MD5(CONCAT_WS('|', policy_no, CAST(effective_from AS STRING))) AS dbt_scd_id,
    effective_from AS dbt_updated_at,
    effective_from AS dbt_valid_from,
    CASE WHEN is_current THEN NULL ELSE effective_to END AS dbt_valid_to
FROM ins_dwh.integration_policy.dim_policy;
