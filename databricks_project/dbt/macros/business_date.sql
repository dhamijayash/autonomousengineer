{# Business date of the run (Control-M ODATE equivalent). Override with --vars '{business_date: 2026-12-03}'. #}
{% macro business_date() -%}
CAST('{{ var("business_date", run_started_at.strftime("%Y-%m-%d")) }}' AS DATE)
{%- endmacro %}
