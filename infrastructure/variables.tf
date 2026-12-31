variable "project_name" {
  description = "Name of the project"
  nullable    = false
  type        = string
  default     = "retailops"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,25}$", var.project_name))
    error_message = "Use 2 to 26 lowercase letters or digits, starting with a letter."
  }
}

variable "environment" {
  description = "Deployment environment"
  nullable    = false
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging or prod."
  }
}

variable "location" {
  description = "Azure region for resource deployment"
  nullable    = false
  type        = string
  default     = "swedencentral"

  validation {
    condition     = length(trimspace(var.location)) > 0
    error_message = "Supply an Azure region."
  }
}

variable "owner" {
  description = "Owner of the infrastructure"
  nullable    = false
  type        = string
  default     = "Abdullahi Omer"

  validation {
    condition     = length(trimspace(var.owner)) > 0
    error_message = "Supply an owner tag."
  }
}

variable "node_count" {
  description = "Number of AKS nodes"
  nullable    = false
  type        = number
  default     = 1

  validation {
    condition     = var.node_count >= 1 && floor(var.node_count) == var.node_count
    error_message = "Use a positive whole number of nodes."
  }
}

variable "enable_aks" {
  description = "Enable deployment of the AKS cluster"
  nullable    = false
  type        = bool
  default     = false
}

variable "aks_vm_size" {
  description = "VM size for the AKS system node pool"
  type        = string
  default     = null

  validation {
    condition     = !var.enable_aks || try(length(trimspace(var.aks_vm_size)) > 0, false)
    error_message = "Set aks_vm_size when enable_aks is true."
  }
}

variable "resource_suffix" {
  description = "Stable suffix for Service Bus, Cosmos DB and Event Hubs names"
  type        = string
  default     = "ao17"
  nullable    = false

  validation {
    condition     = can(regex("^[a-z0-9]{3,10}$", var.resource_suffix))
    error_message = "Use 3 to 10 lowercase letters or digits."
  }
}
