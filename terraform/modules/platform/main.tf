terraform {
  required_version = ">= 1.5.0"
  required_providers {
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.40"
    }
  }
}

resource "databricks_catalog" "bakehouse" {
  name          = var.catalog_name
  comment       = "Catálogo para o pipeline Bakehouse (${var.environment}) gerenciado via Terraform"
  force_destroy = true

  properties = {
    environment = var.environment
    managed_by  = "terraform"
  }

  lifecycle {
    ignore_changes = [
      storage_root,
      properties,
      options
    ]
  }
}

resource "databricks_schema" "bronze" {
  catalog_name  = databricks_catalog.bakehouse.name
  name          = "bronze"
  comment       = "Camada Bronze - Raw Ingestion (Terraform - ${var.environment})"
  force_destroy = true
}

resource "databricks_schema" "silver" {
  catalog_name  = databricks_catalog.bakehouse.name
  name          = "silver"
  comment       = "Camada Silver - Cleaned & Conformed (Terraform - ${var.environment})"
  force_destroy = true
}

resource "databricks_schema" "gold" {
  catalog_name  = databricks_catalog.bakehouse.name
  name          = "gold"
  comment       = "Camada Gold - BI Ready Marts (Terraform - ${var.environment})"
  force_destroy = true
}

resource "databricks_grants" "gold_access" {
  schema = databricks_schema.gold.id

  grant {
    principal  = "account users"
    privileges = ["USE SCHEMA", "SELECT"]
  }
}

resource "databricks_sql_endpoint" "bakehouse_warehouse" {
  count                     = var.create_warehouse ? 1 : 0
  name                      = "sql-warehouse-bakehouse-${var.environment}"
  cluster_size              = "2X-Small"
  min_num_clusters          = 1
  max_num_clusters          = 1
  auto_stop_mins            = 10
  enable_serverless_compute = true

  tags {
    custom_tags {
      key   = "Environment"
      value = var.environment
    }
  }

  lifecycle {
    ignore_changes = all
  }
}
