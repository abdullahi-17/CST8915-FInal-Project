variable "namespace_name" {
  description = "Name of the Event Hubs namespace"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group containing Event Hubs"
  type        = string
}

variable "location" {
  description = "Azure deployment region"
  type        = string
}

variable "eventhub_name" {
  description = "Name of the event hub"
  type        = string
}

variable "partition_count" {
  description = "Number of event hub partitions"
  type        = number
  default     = 2
}

variable "tags" {
  description = "Resource tags"
  type        = map(string)
  default     = {}
}