terraform {
  required_providers {
    azurerm = {
      source = "hashicorp/azurerm"
    }
  }
}

# Event streaming namespace
resource "azurerm_eventhub_namespace" "main" {
  name                = var.namespace_name
  location            = var.location
  resource_group_name = var.resource_group_name

  sku = "Basic"

  tags = var.tags
}

# Stream of fulfilled customer orders
resource "azurerm_eventhub" "orders" {
  name              = var.eventhub_name
  namespace_id      = azurerm_eventhub_namespace.main.id
  partition_count   = var.partition_count
  message_retention = 1
}

# Read-only access for Stream Analytics
resource "azurerm_eventhub_authorization_rule" "analytics" {
  name                = "analytics-listener"
  namespace_name      = azurerm_eventhub_namespace.main.name
  eventhub_name       = azurerm_eventhub.orders.name
  resource_group_name = var.resource_group_name

  listen = true
  send   = false
  manage = false
}