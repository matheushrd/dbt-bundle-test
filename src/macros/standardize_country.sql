{#
  Conform country codes to one canonical name. The source is inconsistent:
  franchises use 'US', customers use 'USA'. Everything else already matches.
#}
{% macro standardize_country(col) -%}
    case upper(trim({{ col }}))
        when 'US'  then 'United States'
        when 'USA' then 'United States'
        else {{ col }}
    end
{%- endmacro %}
