locals {
  prefix          = var.project_name
  resource_suffix = var.resource_suffix

  resource_group_name = "rg-${local.prefix}"
  aks_name            = "aks-${local.prefix}"
  servicebus_name     = "sb-${local.prefix}"
  cosmosdb_name       = "cosmos-${local.prefix}"
  eventhub_name       = "evh-${local.prefix}"
  analytics_name      = "asa-${local.prefix}"

  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "Terraform"
    Course      = "CST8915"
  }
}
