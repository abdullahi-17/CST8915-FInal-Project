variable "namespace_name" {
  description = "Name of the Service Bus namespace"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group containing Service Bus"
  type        = string
}

variable "location" {
  description = "Azure deployment region"
  type        = string
}

variable "sku" {
  description = "Service Bus pricing tier"
  type        = string
  default     = "Basic"

  validation {
    condition     = contains(["Basic", "Standard"], var.sku)
    error_message = "SKU must be Basic or Standard."
  }
}

variable "queue_name" {
  description = "Name of the message queue"
  type        = string
}

variable "tags" {
  description = "Resource tags"
  type        = map(string)
  default     = {}
}