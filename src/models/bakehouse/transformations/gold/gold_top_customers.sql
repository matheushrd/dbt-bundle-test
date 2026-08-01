{{ config(alias='top_customers') }}
-- Gold: customers ranked by lifetime revenue.
select
  c.customer_id,
  c.full_name       as customer_name,
  c.country,
  count(distinct t.transaction_id) as orders,
  sum(t.total_price)               as revenue,
  sum(t.total_price) / count(distinct t.transaction_id) as avg_ticket
from {{ ref('silver_transactions') }} t
join {{ ref('silver_customers') }} c using (customer_id)
group by c.customer_id, c.full_name, c.country
order by revenue desc
