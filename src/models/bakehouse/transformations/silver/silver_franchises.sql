{{ config(alias='franchises') }}
-- Silver: cleaned & conformed franchises. Country standardized (source has 'US').
select
  cast(franchiseID as bigint)          as franchise_id,
  name                                 as franchise_name,
  city,
  district,
  cast(zipcode as string)              as zipcode,
  {{ standardize_country('country') }} as country,
  size,
  cast(longitude as double)            as longitude,
  cast(latitude as double)             as latitude,
  cast(supplierID as bigint)           as supplier_id
from {{ ref('bronze_franchises') }}
