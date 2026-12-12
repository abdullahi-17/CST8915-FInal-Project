output "account_id" {
  description = "Cosmos DB account resource ID"
  value       = azurerm_cosmosdb_account.main.id
}

output "account_name" {
  description = "Cosmos DB account name"
  value       = azurerm_cosmosdb_account.main.name
}

output "endpoint" {
  description = "Cosmos DB account endpoint"
  value       = azurerm_cosmosdb_account.main.endpoint
}

output "database_name" {
  description = "Cosmos DB database name"
  value       = azurerm_cosmosdb_sql_database.main.name
}

output "container_name" {
  description = "Orders container name"
  value       = azurerm_cosmosdb_sql_container.orders.name
}

output "database_id" {
  description = "Cosmos DB SQL database ID"
  value       = azurerm_cosmosdb_sql_database.main.id
}

output "analytics_container_name" {
  description = "Container for processed sales data"
  value       = azurerm_cosmosdb_sql_container.analytics.name
}

output "primary_key" {
  description = "Cosmos DB account authentication key"
  value       = azurerm_cosmosdb_account.main.primary_key
  sensitive   = true
}