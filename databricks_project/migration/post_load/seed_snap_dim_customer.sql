-- Seeds dbt snapshot snap_dim_customer with Redshift SCD2 history so `dbt snapshot` continues it.
CREATE OR REPLACE TABLE ins_dwh.integration_customer.snap_dim_customer AS
SELECT
    party_id,
    party_type,
    full_name,
    date_of_birth,
    age_band,
    gender,
    email,
    phone,
    primary_state_cd,
    primary_postcode,
    marketing_consent,
    customer_status,
    row_hash,
    MD5(CONCAT_WS('|', party_id, CAST(effective_from AS STRING))) AS dbt_scd_id,
    effective_from AS dbt_updated_at,
    effective_from AS dbt_valid_from,
    CASE WHEN is_current THEN NULL ELSE effective_to END AS dbt_valid_to
FROM ins_dwh.integration_customer.dim_customer;
