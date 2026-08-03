variable "databricks_profile" {
  type        = string
  description = "Nome do perfil de autenticação no ~/.databrickscfg"
  default     = "matheushrd"
}

variable "environment" {
  type        = string
  description = "Ambiente de execução (dev ou prod)"
}

variable "catalog_name" {
  type        = string
  description = "Nome do catálogo Unity Catalog"
}

variable "create_warehouse" {
  type        = bool
  description = "Define se deve criar/gerenciar SQL Warehouse no ambiente"
  default     = false
}
