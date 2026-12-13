resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.common_tags
}

module "service_bus" {
  source = "./modules/service-bus"

  namespace_name      = "${local.servicebus_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Basic"
  queue_name          = "orders"

  tags = local.common_tags
}

module "cosmos_db" {
  source = "./modules/cosmos-db"

  account_name        = "${local.cosmosdb_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  database_name  = "orderdb"
  container_name = "orders"
  partition_key  = "/storeId"

  tags = local.common_tags
}

module "event_hubs" {
  source = "./modules/event-hubs"

  namespace_name      = "${local.eventhub_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  eventhub_name   = "order-events"
  partition_count = 2

  tags = local.common_tags
}

module "analytics" {
  source = "./modules/analytics"

  job_name            = local.analytics_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  streaming_units      = 3
  transformation_query = file("${path.module}/../analytics/query.sql")

  tags = local.common_tags
}

module "aks" {
  source = "./modules/aks"

  count = var.enable_aks ? 1 : 0

  cluster_name        = local.aks_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  node_count = var.node_count
  vm_size    = var.aks_vm_size

  tags = local.common_tags
}