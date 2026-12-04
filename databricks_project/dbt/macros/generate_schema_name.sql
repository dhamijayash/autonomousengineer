{# Use the Redshift schema names (e.g. integration_claims) verbatim as Unity Catalog schemas. #}
{% macro generate_schema_name(custom_schema_name, node) -%}
{{ custom_schema_name if custom_schema_name else target.schema }}
{%- endmacro %}
