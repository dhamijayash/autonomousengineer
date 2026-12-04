/* Upsert integration_claims.claim from v_claim (delete + insert pattern, pre-MERGE legacy style). */
CREATE OR REPLACE PROCEDURE integration_claims.sp_merge_claim(p_batch_id BIGINT, p_business_date DATE)
AS $$
DECLARE
    v_deleted  INTEGER := 0;
    v_inserted INTEGER := 0;
BEGIN
    DROP TABLE IF EXISTS stg_claim;
    CREATE TEMP TABLE stg_claim (LIKE integration_claims.claim);

    INSERT INTO stg_claim (
        claim_no, policy_no, loss_date, reported_date, report_lag_days, claim_status, loss_cause,
        loss_state_cd, claimant_party_id, adjuster_id, catastrophe_cd, catastrophe_name, is_catastrophe,
        total_paid, total_reserve, total_recovery, total_incurred, is_open, source_updated_ts, _batch_id)
    SELECT v.claim_no, v.policy_no, v.loss_date, v.reported_date, v.report_lag_days, v.claim_status, v.loss_cause,
           v.loss_state_cd, v.claimant_party_id, v.adjuster_id, v.catastrophe_cd, v.catastrophe_name, v.is_catastrophe,
           v.total_paid, v.total_reserve, v.total_recovery, v.total_incurred, v.is_open, v.source_updated_ts, p_batch_id
      FROM integration_claims.v_claim v
     WHERE v.source_updated_ts >= DATEADD(day, -7, p_business_date)   -- 7-day restatement window
        OR NOT EXISTS (                                                  -- new claim, or payments/reserves moved
            SELECT 1
              FROM integration_claims.claim c
             WHERE c.claim_no = v.claim_no
               AND NVL(c.total_paid, 0)     = NVL(v.total_paid, 0)
               AND NVL(c.total_reserve, 0)  = NVL(v.total_reserve, 0)
               AND NVL(c.total_recovery, 0) = NVL(v.total_recovery, 0));

    DELETE FROM integration_claims.claim
     USING stg_claim s
     WHERE claim.claim_no = s.claim_no;
    GET DIAGNOSTICS v_deleted := ROW_COUNT;

    INSERT INTO integration_claims.claim SELECT * FROM stg_claim;
    GET DIAGNOSTICS v_inserted := ROW_COUNT;

    RAISE INFO 'claim batch %: replaced=%, inserted=%', p_batch_id, v_deleted, v_inserted;
END;
$$ LANGUAGE plpgsql;
