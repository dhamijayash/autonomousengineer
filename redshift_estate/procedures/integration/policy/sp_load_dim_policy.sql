/* SCD Type 2 load of integration_policy.dim_policy from v_dim_policy. */
CREATE OR REPLACE PROCEDURE integration_policy.sp_load_dim_policy(p_batch_id BIGINT, p_business_date DATE)
AS $$
DECLARE
    v_run_ts   TIMESTAMP := GETDATE();
    v_expired  INTEGER := 0;
    v_inserted INTEGER := 0;
BEGIN
    DROP TABLE IF EXISTS stg_dim_policy;
    CREATE TEMP TABLE stg_dim_policy DISTKEY(policy_no) AS
    SELECT * FROM integration_policy.v_dim_policy;

    UPDATE integration_policy.dim_policy
       SET effective_to = v_run_ts,
           is_current   = FALSE,
           _batch_id    = p_batch_id
      FROM stg_dim_policy s
     WHERE dim_policy.policy_no = s.policy_no
       AND dim_policy.is_current = TRUE
       AND dim_policy.row_hash <> s.row_hash;
    GET DIAGNOSTICS v_expired := ROW_COUNT;

    INSERT INTO integration_policy.dim_policy (
        policy_no, product_cd, product_line, party_id, broker_id, inception_date, expiry_date,
        policy_status, sum_insured, currency_cd, channel, state_cd, policy_term_months,
        endorsement_count, row_hash, effective_from, effective_to, is_current, _batch_id)
    SELECT s.policy_no, s.product_cd, s.product_line, s.party_id, s.broker_id, s.inception_date, s.expiry_date,
           s.policy_status, s.sum_insured, s.currency_cd, s.channel, s.state_cd, s.policy_term_months,
           s.endorsement_count, s.row_hash, v_run_ts, '9999-12-31'::TIMESTAMP, TRUE, p_batch_id
      FROM stg_dim_policy s
     WHERE NOT EXISTS (
            SELECT 1
              FROM integration_policy.dim_policy d
             WHERE d.policy_no = s.policy_no
               AND d.is_current = TRUE);
    GET DIAGNOSTICS v_inserted := ROW_COUNT;

    RAISE INFO 'dim_policy batch %: expired=%, inserted=%', p_batch_id, v_expired, v_inserted;
END;
$$ LANGUAGE plpgsql;
