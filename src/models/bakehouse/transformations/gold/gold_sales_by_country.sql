{{ config(alias='sales_by_country') }}
-- Gold: revenue, orders and average ticket per franchise country.
select
  franchise_country               as country,
  count(distinct transaction_id)  as orders,
  count(distinct franchise_id)    as franchises,
  sum(total_price)                as revenue,
  sum(total_price) / count(distinct transaction_id) as avg_ticket
from {{ ref('silver_transactions') }}
group by franchise_country
order by revenue desc
