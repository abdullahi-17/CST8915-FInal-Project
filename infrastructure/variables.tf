variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "retailops"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging or prod."
  }
}

variable "location" {
  description = "Azure region for resource deployment"
  type        = string
  default     = "swedencentral"
}

variable "owner" {
  description = "Owner of the infrastructure"
  type        = string
  default     = "Abdullahi Omer"
}

variable "node_count" {
  description = "Number of AKS nodes"
  type        = number
  default     = 1
}