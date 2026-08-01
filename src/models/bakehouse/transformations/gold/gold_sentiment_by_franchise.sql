{{ config(alias='sentiment_by_franchise') }}
-- Gold: review sentiment breakdown per franchise.
select
  franchise_id,
  franchise_name,
  franchise_country                                          as country,
  count(*)                                                   as total_reviews,
  sum(case when sentiment = 'positive' then 1 else 0 end)    as positive,
  sum(case when sentiment = 'negative' then 1 else 0 end)    as negative,
  sum(case when sentiment = 'neutral'  then 1 else 0 end)    as neutral,
  sum(case when sentiment = 'mixed'    then 1 else 0 end)    as mixed,
  round(
    100.0 * sum(case when sentiment = 'positive' then 1 else 0 end) / count(*),
    1
  )                                                          as positive_pct
from {{ ref('silver_reviews_sentiment') }}
group by franchise_id, franchise_name, franchise_country
order by total_reviews desc
