CREATE OR REPLACE VIEW insights_finance.v_combined_ratio_quarterly AS
WITH q AS (
    SELECT etl_control.f_fiscal_quarter(lr.accounting_period) AS fiscal_quarter,
           lr.product_line,
           SUM(lr.net_premium) AS net_premium,
           SUM(lr.net_incurred) AS net_incurred
    FROM insights_finance.loss_ratio_monthly lr
    GROUP BY 1, 2
),
exp AS (
    SELECT etl_control.f_fiscal_quarter(gl.accounting_period) AS fiscal_quarter,
           SUM(gl.amount_aud) AS total_expenses
    FROM integration_finance.gl_journal_line gl
    WHERE gl.account_type = 'EXPENSE'
    GROUP BY 1
),
alloc AS (
    SELECT q.*,
           q.net_premium / NULLIF(SUM(q.net_premium) OVER (PARTITION BY q.fiscal_quarter), 0) AS premium_share
    FROM q
)
SELECT
    a.fiscal_quarter,
    a.product_line,
    a.net_premium,
    a.net_incurred,
    ROUND(NVL(e.total_expenses, 0) * NVL(a.premium_share, 0), 2) AS allocated_expenses,
    ROUND(a.net_incurred / NULLIF(a.net_premium, 0), 4) AS loss_ratio,
    ROUND(NVL(e.total_expenses, 0) * NVL(a.premium_share, 0) / NULLIF(a.net_premium, 0), 4) AS expense_ratio,
    ROUND((a.net_incurred + NVL(e.total_expenses, 0) * NVL(a.premium_share, 0))
          / NULLIF(a.net_premium, 0), 4) AS combined_ratio
FROM alloc a
LEFT JOIN exp e ON e.fiscal_quarter = a.fiscal_quarter;
