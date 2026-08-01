{{ config(alias='customers') }}
-- Bronze: raw ingestion of sales_customers. Materialized as customers in the bronze schema.
select
  *,
  current_timestamp()                     as _ingested_at,
  'samples.bakehouse.sales_customers' as _source_table
from {{ source('bakehouse', 'sales_customers') }}
