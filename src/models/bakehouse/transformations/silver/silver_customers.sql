{{ config(alias='customers') }}
-- Silver: cleaned & conformed customers. Country standardized (source has 'USA').
select
  cast(customerID as bigint)              as customer_id,
  first_name,
  last_name,
  concat_ws(' ', first_name, last_name)   as full_name,
  email_address,
  phone_number,
  address,
  city,
  state,
  {{ standardize_country('country') }}    as country,
  continent,
  cast(postal_zip_code as string)         as postal_zip_code,
  gender
from {{ ref('bronze_customers') }}
