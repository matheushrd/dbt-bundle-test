{{ config(alias='transactions') }}
-- Bronze: raw ingestion of sales_transactions. Materialized as transactions in the bronze schema.
select
  *,
  current_timestamp()                     as _ingested_at,
  'samples.bakehouse.sales_transactions' as _source_table
from {{ source('bakehouse', 'sales_transactions') }}
