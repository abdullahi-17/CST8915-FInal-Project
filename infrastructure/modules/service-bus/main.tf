terraform {
  required_providers {
    azurerm = {
      source = "hashicorp/azurerm"
    }
  }
}

# Managed messaging namespace
resource "azurerm_servicebus_namespace" "main" {
  name                = var.namespace_name
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = var.sku

  tags = var.tags
}

# Queue for customer orders
resource "azurerm_servicebus_queue" "orders" {
  name         = var.queue_name
  namespace_id = azurerm_servicebus_namespace.main.id

  max_delivery_count = 10
}