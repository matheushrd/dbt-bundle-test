variable "databricks_profile" {
  type        = string
  description = "Nome do perfil de autenticação no ~/.databrickscfg"
  default     = "matheushrd"
}

variable "environment" {
  type        = string
  description = "Ambiente de execução"
  default     = "prod"
}

variable "catalog_name" {
  type        = string
  description = "Nome do catálogo Unity Catalog"
  default     = "bakehouse_prod"
}
