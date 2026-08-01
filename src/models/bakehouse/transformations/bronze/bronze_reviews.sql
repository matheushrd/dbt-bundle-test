{{ config(alias='reviews') }}
-- Bronze: raw ingestion of media_customer_reviews. Materialized as reviews in the bronze schema.
select
  *,
  current_timestamp()                     as _ingested_at,
  'samples.bakehouse.media_customer_reviews' as _source_table
from {{ source('bakehouse', 'media_customer_reviews') }}
