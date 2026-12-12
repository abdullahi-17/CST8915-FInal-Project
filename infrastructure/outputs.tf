output "resource_group_name" {
  description = "Name of the RetailOps resource group"
  value       = azurerm_resource_group.main.name
}

output "location" {
  description = "Azure deployment region"
  value       = azurerm_resource_group.main.location
}

output "resource_group_id" {
  description = "Azure resource group ID"
  value       = azurerm_resource_group.main.id
}