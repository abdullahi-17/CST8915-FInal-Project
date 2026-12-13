# Event Hub input for Stream Analytics
resource "azurerm_stream_analytics_stream_input_eventhub" "orders" {
  name                      = "orders-input"
  stream_analytics_job_name = module.analytics.job_name
  resource_group_name       = azurerm_resource_group.main.name

  eventhub_name                = module.event_hubs.eventhub_name
  servicebus_namespace         = module.event_hubs.namespace_name
  eventhub_consumer_group_name = "$Default"

  shared_access_policy_name = module.event_hubs.listener_name
  shared_access_policy_key  = module.event_hubs.listener_key

  serialization {
    type     = "Json"
    encoding = "UTF8"
  }
}

# Cosmos DB output for processed sales
resource "azurerm_stream_analytics_output_cosmosdb" "sales" {
  name                     = "sales-output"
  stream_analytics_job_id  = module.analytics.job_id
  cosmosdb_account_key     = module.cosmos_db.primary_key
  cosmosdb_sql_database_id = module.cosmos_db.database_id

  container_name = module.cosmos_db.analytics_container_name
  document_id    = "id"
}