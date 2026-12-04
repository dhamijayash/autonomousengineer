/* SCD Type 2 load of integration_customer.dim_customer from v_dim_customer. */
CREATE OR REPLACE PROCEDURE integration_customer.sp_load_dim_customer(p_batch_id BIGINT, p_business_date DATE)
AS $$
DECLARE
    v_run_ts   TIMESTAMP := GETDATE();
    v_high_ts  TIMESTAMP := '9999-12-31 00:00:00';
    v_expired  INTEGER := 0;
    v_inserted INTEGER := 0;
BEGIN
    DROP TABLE IF EXISTS stg_dim_customer;
    CREATE TEMP TABLE stg_dim_customer DISTKEY(party_id) AS
    SELECT * FROM integration_customer.v_dim_customer;

    -- 1. Close current versions whose attributes changed
    UPDATE integration_customer.dim_customer
       SET effective_to = v_run_ts,
           is_current   = FALSE,
           _batch_id    = p_batch_id
      FROM stg_dim_customer s
     WHERE dim_customer.party_id = s.party_id
       AND dim_customer.is_current = TRUE
       AND dim_customer.row_hash <> s.row_hash;
    GET DIAGNOSTICS v_expired := ROW_COUNT;

    -- 2. Insert new customers and new versions of changed customers
    INSERT INTO integration_customer.dim_customer (
        party_id, party_type, full_name, date_of_birth, age_band, gender, email, phone,
        primary_state_cd, primary_postcode, marketing_consent, customer_status, row_hash,
        effective_from, effective_to, is_current, _batch_id)
    SELECT s.party_id, s.party_type, s.full_name, s.date_of_birth, s.age_band, s.gender, s.email, s.phone,
           s.primary_state_cd, s.primary_postcode, s.marketing_consent, s.customer_status, s.row_hash,
           v_run_ts, v_high_ts, TRUE, p_batch_id
      FROM stg_dim_customer s
      LEFT JOIN integration_customer.dim_customer d
             ON d.party_id = s.party_id
            AND d.is_current = TRUE
     WHERE d.party_id IS NULL;
    GET DIAGNOSTICS v_inserted := ROW_COUNT;

    RAISE INFO 'dim_customer batch %: expired=%, inserted=%', p_batch_id, v_expired, v_inserted;
END;
$$ LANGUAGE plpgsql;
