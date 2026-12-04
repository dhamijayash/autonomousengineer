{# Ported from Redshift UDF etl_control.f_fiscal_quarter(CHAR(6)) RETURNS VARCHAR(7) #}
{% macro f_fiscal_quarter(arg1) -%}
'FY' || RIGHT(CAST((CAST(LEFT(({{ arg1 }}), 4) AS INT) + CASE WHEN CAST(RIGHT(({{ arg1 }}), 2) AS INT) >= 7 THEN 1 ELSE 0 END) AS STRING), 2) || 'Q' || CAST((((CAST(RIGHT(({{ arg1 }}), 2) AS INT) + 5) % 12 DIV 3) + 1) AS STRING)
{%- endmacro %}
