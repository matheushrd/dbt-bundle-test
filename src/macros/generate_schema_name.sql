{#
  Use the custom schema name verbatim (bronze/silver/gold) instead of dbt's
  default <target_schema>_<custom> concatenation. The layer schema is the single
  source of truth, supplied per model via +schema from the bundle vars.
#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.schema }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
