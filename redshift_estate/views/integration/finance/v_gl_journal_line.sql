/* Period-sliced by procedures/integration/finance/sp_load_gl_journal_line.sql. */
CREATE OR REPLACE VIEW integration_finance.v_gl_journal_line AS
WITH fx AS (
    SELECT r.currency_cd,
           r.rate_dt,
           r.rate_to_aud,
           LEAD(r.rate_dt) OVER (PARTITION BY r.currency_cd ORDER BY r.rate_dt) AS next_rate_dt
    FROM (SELECT DISTINCT currency_cd, rate_dt, rate_to_aud FROM ingestion_finance.raw_fx_rate) r
),
jl AS (
    SELECT j.*,
           ROW_NUMBER() OVER (PARTITION BY j.journal_id, j.journal_line_no ORDER BY j._load_ts DESC) AS rn
    FROM ingestion_finance.raw_gl_journal j
)
SELECT
    jl.journal_id,
    jl.journal_line_no,
    jl.account_cd,
    NVL(a.account_type, 'UNMAPPED') AS account_type,
    jl.cost_centre_cd,
    jl.posting_dt AS posting_date,
    REPLACE(jl.period_cd, '-', '')::CHAR(6) AS accounting_period,
    NVL(jl.debit_amt, 0) - NVL(jl.credit_amt, 0) AS amount_local,
    jl.currency_cd,
    CASE WHEN jl.currency_cd = 'AUD' THEN 1 ELSE fx.rate_to_aud END AS fx_rate,
    ROUND((NVL(jl.debit_amt, 0) - NVL(jl.credit_amt, 0))
          * CASE WHEN jl.currency_cd = 'AUD' THEN 1 ELSE fx.rate_to_aud END, 2) AS amount_aud,
    jl.source_ref
FROM jl
LEFT JOIN integration_finance.dim_gl_account a ON a.account_cd = jl.account_cd
LEFT JOIN fx
       ON fx.currency_cd = jl.currency_cd
      AND jl.posting_dt >= fx.rate_dt
      AND (jl.posting_dt < fx.next_rate_dt OR fx.next_rate_dt IS NULL)
WHERE jl.rn = 1;
