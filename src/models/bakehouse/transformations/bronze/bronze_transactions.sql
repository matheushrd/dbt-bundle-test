{{ config(
    alias='transactions',
    materialized='incremental',
    unique_key='transactionID',
    incremental_strategy='merge'
) }}
-- Bronze: raw ingestion of sales_transactions. Materialized as transactions in the bronze schema.
select
  *,
  current_timestamp()                     as _ingested_at,
  'samples.bakehouse.sales_transactions' as _source_table
from {{ source('bakehouse', 'sales_transactions') }}

{% if is_incremental() %}
  {% if var('start_date', '') != '' %}
    where cast(dateTime as date) >= cast('{{ var("start_date") }}' as date)
  {% else %}
    where cast(dateTime as timestamp) > (select coalesce(max(cast(dateTime as timestamp)), timestamp '1900-01-01') from {{ this }})
  {% endif %}
{% endif %}
