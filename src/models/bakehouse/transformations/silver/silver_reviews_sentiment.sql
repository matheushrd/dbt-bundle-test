{{ config(
    alias='reviews_sentiment',
    materialized='incremental',
    unique_key='review_id',
    incremental_strategy='merge'
) }}
-- Silver: reviews scored with the built-in ai_analyze_sentiment function.
-- Returns positive / negative / neutral / mixed per review text.
select
  cast(r.new_id as bigint)            as review_id,
  cast(r.franchiseID as bigint)       as franchise_id,
  f.franchise_name,
  f.country                           as franchise_country,
  cast(r.review_date as timestamp)    as reviewed_at,
  cast(r.review_date as date)         as review_date,
  r.review                            as review_text,
  ai_analyze_sentiment(r.review)      as sentiment
from {{ ref('bronze_reviews') }} r
left join {{ ref('silver_franchises') }} f
  on cast(r.franchiseID as bigint) = f.franchise_id

{% if is_incremental() %}
  where cast(r.review_date as timestamp) > (select coalesce(max(reviewed_at), timestamp '1900-01-01') from {{ this }})
{% endif %}
