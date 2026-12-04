/* Transform view feeding SCD2 load of integration_policy.dim_policy
   (see procedures/integration/policy/sp_load_dim_policy.sql). */
CREATE OR REPLACE VIEW integration_policy.v_dim_policy AS
WITH latest_policy AS (
    SELECT p.*,
           ROW_NUMBER() OVER (PARTITION BY p.policy_no ORDER BY p.updated_ts DESC, p._load_ts DESC) AS rn
    FROM ingestion_policy.raw_policy p
),
endorsements AS (
    SELECT e.policy_no,
           COUNT(DISTINCT e.endorsement_id) AS endorsement_count
    FROM ingestion_policy.raw_endorsement e
    GROUP BY e.policy_no
),
base AS (
    SELECT lp.policy_no,
           UPPER(lp.product_cd) AS product_cd,
           CASE UPPER(lp.product_cd)
               WHEN 'MOT' THEN 'Motor'
               WHEN 'HOM' THEN 'Home'
               WHEN 'CTP' THEN 'CTP'
               WHEN 'LIF' THEN 'Life'
               WHEN 'COM' THEN 'Commercial'
               WHEN 'TRV' THEN 'Travel'
               ELSE 'Other'
           END AS product_line,
           lp.party_id,
           lp.broker_id,
           TO_DATE(lp.inception_dt, 'YYYYMMDD') AS inception_date,
           TO_DATE(lp.expiry_dt, 'YYYYMMDD') AS expiry_date,
           DECODE(lp.status_cd, 'IF', 'IN_FORCE', 'CN', 'CANCELLED', 'LA', 'LAPSED',
                  'EX', 'EXPIRED', 'UNKNOWN') AS policy_status,
           lp.sum_insured,
           NVL(lp.currency_cd, 'AUD') AS currency_cd,
           DECODE(lp.channel_cd, 'DIR', 'DIRECT', 'BRK', 'BROKER', 'AGG', 'AGGREGATOR',
                  'PTN', 'PARTNER', 'OTHER') AS channel,
           UPPER(lp.state_cd) AS state_cd,
           NVL(e.endorsement_count, 0) AS endorsement_count
    FROM latest_policy lp
    LEFT JOIN endorsements e ON e.policy_no = lp.policy_no
    WHERE lp.rn = 1
      AND lp.status_cd <> 'QT'   -- quotes are not policies
)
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
    DATEDIFF(month, inception_date, expiry_date) AS policy_term_months,
    endorsement_count,
    MD5(NVL(product_cd, '') || '|' || NVL(party_id, '') || '|' || NVL(broker_id, '') || '|'
        || NVL(inception_date::VARCHAR, '') || '|' || NVL(expiry_date::VARCHAR, '') || '|'
        || NVL(policy_status, '') || '|' || NVL(sum_insured::VARCHAR, '') || '|'
        || NVL(channel, '') || '|' || NVL(state_cd, '') || '|' || endorsement_count::VARCHAR) AS row_hash
FROM base;
