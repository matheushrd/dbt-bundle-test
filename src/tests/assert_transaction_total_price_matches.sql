-- Teste de Consistência Matemática:
-- Garante que o total_price na silver_transactions é igual a quantity * unit_price.
select
    transaction_id,
    quantity,
    unit_price,
    total_price,
    (quantity * unit_price) as calculated_total
from {{ ref('silver_transactions') }}
where abs(total_price - (quantity * unit_price)) > 0.01
