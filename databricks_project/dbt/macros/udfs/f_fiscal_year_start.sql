{# Ported from Redshift UDF etl_control.f_fiscal_year_start(DATE) RETURNS DATE #}
{% macro f_fiscal_year_start(arg1) -%}
CAST(DATE_ADD(MONTH, 6, DATE_TRUNC('YEAR', DATE_ADD(MONTH, -6, ({{ arg1 }})))) AS DATE)
{%- endmacro %}
