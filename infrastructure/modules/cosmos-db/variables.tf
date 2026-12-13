variable "account_name" {
  description = "Name of the Cosmos DB account"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group containing Cosmos DB"
  type        = string
}

variable "location" {
  description = "Azure deployment region"
  type        = string
}

variable "database_name" {
  description = "Cosmos DB database name"
  type        = string
}

variable "container_name" {
  description = "Container used to store orders"
  type        = string
}

variable "partition_key" {
  description = "Partition key path for the order container"
  type        = string
  default     = "/storeId"
}

variable "tags" {
  description = "Resource tags"
  type        = map(string)
  default     = {}
}