resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.common_tags
}

module "service_bus" {
  source = "./modules/service-bus"

  namespace_name      = "${local.servicebus_name}-ao17"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Basic"
  queue_name          = "orders"

  tags = local.common_tags
}
