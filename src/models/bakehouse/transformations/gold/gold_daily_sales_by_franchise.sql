{{ config(alias='daily_sales_by_franchise') }}
-- Gold: one row per franchise per day. Revenue, orders, average ticket.
select
  transaction_date,
  franchise_id,
  franchise_name,
  franchise_country                       as country,
  count(distinct transaction_id)          as orders,
  sum(total_price)                        as revenue,
  sum(total_price) / count(distinct transaction_id) as avg_ticket
from {{ ref('silver_transactions') }}
group by transaction_date, franchise_id, franchise_name, franchise_country
