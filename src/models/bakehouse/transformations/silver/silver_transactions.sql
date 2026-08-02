{{ config(
    alias='transactions',
    materialized='incremental',
    unique_key='transaction_id',
    incremental_strategy='merge'
) }}
-- Silver: typed, date-derived, and enriched transactions.
-- Joins franchise (name/city/country) and customer (name) onto each sale.
with t as (
  select
    cast(transactionID as bigint)      as transaction_id,
    cast(customerID as bigint)         as customer_id,
    cast(franchiseID as bigint)        as franchise_id,
    cast(dateTime as timestamp)        as transacted_at,
    cast(dateTime as date)             as transaction_date,
    year(dateTime)                     as transaction_year,
    month(dateTime)                    as transaction_month,
    day(dateTime)                      as transaction_day,
    product,
    cast(quantity as int)              as quantity,
    cast(unitPrice as decimal(10,2))   as unit_price,
    cast(totalPrice as decimal(12,2))  as total_price,
    lower(paymentMethod)               as payment_method
  from {{ ref('bronze_transactions') }}

  {% if is_incremental() %}
    {% if var('start_date', '') != '' %}
      where cast(dateTime as date) >= cast('{{ var("start_date") }}' as date)
    {% else %}
      where cast(dateTime as timestamp) > (select coalesce(max(transacted_at), timestamp '1900-01-01') from {{ this }})
    {% endif %}
  {% endif %}
)
select
  t.*,
  f.franchise_name,
  f.city          as franchise_city,
  f.country       as franchise_country,
  c.full_name     as customer_name
from t
left join {{ ref('silver_franchises') }} f using (franchise_id)
left join {{ ref('silver_customers') }}  c using (customer_id)
