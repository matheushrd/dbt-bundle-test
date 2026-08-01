{{ config(alias='franchises') }}
-- Bronze: raw ingestion of sales_franchises. Materialized as franchises in the bronze schema.
select
  *,
  current_timestamp()                     as _ingested_at,
  'samples.bakehouse.sales_franchises' as _source_table
from {{ source('bakehouse', 'sales_franchises') }}
