output "namespace_id" {
  description = "Event Hubs namespace resource ID"
  value       = azurerm_eventhub_namespace.main.id
}

output "namespace_name" {
  description = "Event Hubs namespace name"
  value       = azurerm_eventhub_namespace.main.name
}

output "eventhub_name" {
  description = "Name of the order event hub"
  value       = azurerm_eventhub.orders.name
}

output "eventhub_id" {
  description = "Event hub resource ID"
  value       = azurerm_eventhub.orders.id
}

output "listener_name" {
  description = "Event Hub listener policy name"
  value       = azurerm_eventhub_authorization_rule.analytics.name
}

output "listener_key" {
  description = "Read-only Event Hub authentication key"
  value       = azurerm_eventhub_authorization_rule.analytics.primary_key
  sensitive   = true
}