output "catalog_id" {
  value       = module.platform.catalog_id
  description = "ID do catálogo Unity Catalog criado para prod"
}

output "warehouse_id" {
  value       = module.platform.warehouse_id
  description = "ID do SQL Warehouse criado para prod"
}
