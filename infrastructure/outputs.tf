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
output "servicebus_namespace" {
  description = "Service Bus namespace name"
  value       = module.service_bus.namespace_name
}

output "servicebus_queue" {
  description = "Service Bus orders queue"
  value       = module.service_bus.queue_name
}

output "cosmosdb_account_name" {
  description = "Cosmos DB account name"
  value       = module.cosmos_db.account_name
}

output "cosmosdb_endpoint" {
  description = "Cosmos DB endpoint"
  value       = module.cosmos_db.endpoint
}

output "cosmosdb_database" {
  description = "Orders database"
  value       = module.cosmos_db.database_name
}

output "cosmosdb_container" {
  description = "Orders container"
  value       = module.cosmos_db.container_name
}

output "eventhub_namespace" {
  description = "Event Hubs namespace"
  value       = module.event_hubs.namespace_name
}

output "eventhub_name" {
  description = "Order event stream name"
  value       = module.event_hubs.eventhub_name
}

output "workload_identity_client_ids" {
  description = "Managed identity client IDs for Kubernetes"

  value = {
    for name, identity in azurerm_user_assigned_identity.workload :
    name => identity.client_id
  }
}
