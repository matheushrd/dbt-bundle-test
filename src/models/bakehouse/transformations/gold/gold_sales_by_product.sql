{{ config(alias='sales_by_product') }}
-- Gold: product mix. Revenue, units and orders per product.
select
  product,
  count(distinct transaction_id)  as orders,
  sum(quantity)                   as units_sold,
  sum(total_price)                as revenue,
  sum(total_price) / count(distinct transaction_id) as avg_ticket
from {{ ref('silver_transactions') }}
group by product
order by revenue desc
