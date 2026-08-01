{{ config(alias='franchise_performance') }}
-- Gold: per-franchise scorecard with geography for the map widget.
with sales as (
  select
    franchise_id,
    count(distinct transaction_id) as orders,
    sum(total_price)               as revenue,
    sum(total_price) / count(distinct transaction_id) as avg_ticket
  from {{ ref('silver_transactions') }}
  group by franchise_id
)
select
  f.franchise_id,
  f.franchise_name,
  f.city,
  f.country,
  f.latitude,
  f.longitude,
  coalesce(s.orders, 0)      as orders,
  coalesce(s.revenue, 0)     as revenue,
  s.avg_ticket
from {{ ref('silver_franchises') }} f
left join sales s using (franchise_id)
order by revenue desc
