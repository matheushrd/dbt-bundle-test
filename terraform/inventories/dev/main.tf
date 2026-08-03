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

import {
  to = module.platform.databricks_catalog.bakehouse
  id = var.catalog_name
}

import {
  to = module.platform.databricks_schema.bronze
  id = "${var.catalog_name}.bronze"
}

import {
  to = module.platform.databricks_schema.silver
  id = "${var.catalog_name}.silver"
}

import {
  to = module.platform.databricks_schema.gold
  id = "${var.catalog_name}.gold"
}

module "platform" {
  source = "../../modules/platform"

  databricks_profile = var.databricks_profile
  environment        = var.environment
  catalog_name       = var.catalog_name
}
