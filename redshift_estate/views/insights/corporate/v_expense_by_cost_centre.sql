CREATE OR REPLACE VIEW insights_corporate.v_expense_by_cost_centre AS
SELECT
    gl.accounting_period,
    cc.cost_centre_cd,
    cc.cost_centre_name,
    cc.division,
    SUM(gl.amount_aud) AS actual_expense,
    MAX(cc.monthly_budget) AS monthly_budget,
    SUM(gl.amount_aud) - MAX(cc.monthly_budget) AS variance_amt,
    ROUND((SUM(gl.amount_aud) - MAX(cc.monthly_budget)) / NULLIF(MAX(cc.monthly_budget), 0) * 100, 4) AS variance_pct
FROM integration_finance.gl_journal_line gl
JOIN integration_corporate.dim_cost_centre cc ON cc.cost_centre_cd = gl.cost_centre_cd
WHERE gl.account_type = 'EXPENSE'
GROUP BY gl.accounting_period, cc.cost_centre_cd, cc.cost_centre_name, cc.division;
