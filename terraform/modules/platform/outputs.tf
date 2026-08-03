output "catalog_id" {
  value       = databricks_catalog.bakehouse.id
  description = "ID do catálogo Unity Catalog criado"
}

output "warehouse_id" {
  value       = one(databricks_sql_endpoint.bakehouse_warehouse[*].id)
  description = "ID do SQL Warehouse criado (null se não houver warehouse)"
}
