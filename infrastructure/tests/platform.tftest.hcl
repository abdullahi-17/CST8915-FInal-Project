mock_provider "azurerm" {}

run "release_topology" {
  command = plan

  assert {
    condition = (
      output.resource_group_name == "rg-retailops" &&
      output.location == "swedencentral" &&
      output.servicebus_namespace == "sb-retailops-ao17" &&
      output.servicebus_queue == "orders" &&
      output.cosmosdb_account_name == "cosmos-retailops-ao17" &&
      output.cosmosdb_database == "orderdb" &&
      output.cosmosdb_container == "orders" &&
      output.eventhub_namespace == "evh-retailops-ao17" &&
      output.eventhub_name == "order-events" &&
      azurerm_stream_analytics_output_cosmosdb.sales.container_name == "analytics"
    )
    error_message = "The release example must match the recorded messaging and storage names."
  }

  assert {
    condition = (
      length(module.aks) == 1 &&
      length(output.workload_identity_client_ids) == 2 &&
      azurerm_federated_identity_credential.workload["order"].subject == "system:serviceaccount:retailops:order-service" &&
      azurerm_federated_identity_credential.workload["makeline"].subject == "system:serviceaccount:retailops:makeline-service" &&
      azurerm_role_assignment.order_sender[0].role_definition_name == "Azure Service Bus Data Sender" &&
      azurerm_role_assignment.makeline_receiver[0].role_definition_name == "Azure Service Bus Data Receiver" &&
      azurerm_role_assignment.makeline_eventhub_sender[0].role_definition_name == "Azure Event Hubs Data Sender"
    )
    error_message = "Check workload identities, service accounts and messaging roles."
  }
}

run "without_aks" {
  command = plan
  variables {
    enable_aks      = false
    aks_vm_size     = null
    resource_suffix = "demo1"
  }

  assert {
    condition = (
      length(module.aks) == 0 &&
      length(output.workload_identity_client_ids) == 0 &&
      length(azurerm_federated_identity_credential.workload) == 0 &&
      length(azurerm_role_assignment.order_sender) == 0 &&
      length(azurerm_role_assignment.makeline_receiver) == 0 &&
      length(azurerm_role_assignment.makeline_eventhub_sender) == 0 &&
      length(azurerm_cosmosdb_sql_role_assignment.makeline) == 0 &&
      output.servicebus_namespace == "sb-retailops-demo1" &&
      output.cosmosdb_account_name == "cosmos-retailops-demo1" &&
      output.eventhub_namespace == "evh-retailops-demo1"
    )
    error_message = "Disabling AKS must remove workload access and preserve the data services."
  }
}

run "reject_missing_vm_size" {
  command = plan
  variables {
    enable_aks  = true
    aks_vm_size = null
  }
  expect_failures = [var.aks_vm_size]
}

run "reject_fractional_nodes" {
  command = plan
  variables {
    node_count = 1.5
  }
  expect_failures = [var.node_count]
}

run "reject_invalid_suffix" {
  command = plan
  variables {
    resource_suffix = "bad suffix"
  }
  expect_failures = [var.resource_suffix]
}
