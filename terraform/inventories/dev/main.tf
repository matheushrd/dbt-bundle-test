terraform {
  required_version = ">= 1.5.0"
  required_providers {
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.40"
    }
  }
}

provider "databricks" {
  profile = var.databricks_profile
}

module "platform" {
  source = "../../modules/platform"

  databricks_profile = var.databricks_profile
  environment        = var.environment
  catalog_name       = var.catalog_name
}
