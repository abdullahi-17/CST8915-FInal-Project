terraform {
  required_providers {
    azurerm = {
      source = "hashicorp/azurerm"
    }
  }
}

resource "azurerm_stream_analytics_job" "main" {
  name                = var.job_name
  resource_group_name = var.resource_group_name
  location            = var.location

  compatibility_level = "1.2"
  data_locale         = "en-US"
  streaming_units     = var.streaming_units
  sku_name            = "StandardV2"

  events_late_arrival_max_delay_in_seconds = 60
  events_out_of_order_max_delay_in_seconds = 5
  events_out_of_order_policy               = "Adjust"
  output_error_policy                      = "Stop"

  transformation_query = var.transformation_query

  tags = var.tags
}