{{ config(alias='suppliers') }}
-- Bronze: raw ingestion of sales_suppliers. Materialized as suppliers in the bronze schema.
select
  *,
  current_timestamp()                     as _ingested_at,
  'samples.bakehouse.sales_suppliers' as _source_table
from {{ source('bakehouse', 'sales_suppliers') }}
