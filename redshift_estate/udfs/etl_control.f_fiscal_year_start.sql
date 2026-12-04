/* First day of the Australian fiscal year (1 July) containing the given date. */
CREATE OR REPLACE FUNCTION etl_control.f_fiscal_year_start(DATE)
RETURNS DATE
STABLE
AS $$
    SELECT DATEADD(month, 6, DATE_TRUNC('year', DATEADD(month, -6, $1)))::DATE
$$ LANGUAGE sql;
