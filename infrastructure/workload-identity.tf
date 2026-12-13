locals {
  workload_identities = {
    order    = "order-service"
    makeline = "makeline-service"
  }
}

resource "azurerm_user_assigned_identity" "workload" {
  for_each = var.enable_aks ? local.workload_identities : {}

  name                = "id-${local.prefix}-${each.key}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

resource "azurerm_federated_identity_credential" "workload" {
  for_each = azurerm_user_assigned_identity.workload

  name                      = "fic-${local.prefix}-${each.key}"
  user_assigned_identity_id = each.value.id
  audience                  = ["api://AzureADTokenExchange"]
  issuer                    = module.aks[0].oidc_issuer_url
  subject                   = "system:serviceaccount:retailops:${local.workload_identities[each.key]}"
}

resource "azurerm_role_assignment" "order_sender" {
  count = var.enable_aks ? 1 : 0

  scope                = module.service_bus.queue_id
  role_definition_name = "Azure Service Bus Data Sender"
  principal_id         = azurerm_user_assigned_identity.workload["order"].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "makeline_receiver" {
  count = var.enable_aks ? 1 : 0

  scope                = module.service_bus.queue_id
  role_definition_name = "Azure Service Bus Data Receiver"
  principal_id         = azurerm_user_assigned_identity.workload["makeline"].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_cosmosdb_sql_role_assignment" "makeline" {
  count = var.enable_aks ? 1 : 0

  resource_group_name = azurerm_resource_group.main.name
  account_name        = module.cosmos_db.account_name

  role_definition_id = "${module.cosmos_db.account_id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002"

  principal_id = azurerm_user_assigned_identity.workload["makeline"].principal_id

  scope = "${module.cosmos_db.account_id}/dbs/${module.cosmos_db.database_name}/colls/${module.cosmos_db.container_name}"
}

output "workload_identity_client_ids" {
  description = "Managed identity client IDs for Kubernetes"

  value = {
    for name, identity in azurerm_user_assigned_identity.workload :
    name => identity.client_id
  }
}

resource "azurerm_role_assignment" "makeline_eventhub_sender" {
  count = var.enable_aks ? 1 : 0

  scope                = module.event_hubs.eventhub_id
  role_definition_name = "Azure Event Hubs Data Sender"
  principal_id         = azurerm_user_assigned_identity.workload["makeline"].principal_id
  principal_type       = "ServicePrincipal"
}
