/* Australian fiscal quarter label for a YYYYMM accounting period, e.g. '202408' -> 'FY25Q1'. */
CREATE OR REPLACE FUNCTION etl_control.f_fiscal_quarter(CHAR(6))
RETURNS VARCHAR(7)
STABLE
AS $$
    SELECT 'FY' || RIGHT((LEFT($1, 4)::INT + CASE WHEN RIGHT($1, 2)::INT >= 7 THEN 1 ELSE 0 END)::VARCHAR, 2)
           || 'Q' || ((MOD(RIGHT($1, 2)::INT + 5, 12) / 3) + 1)::VARCHAR
$$ LANGUAGE sql;
