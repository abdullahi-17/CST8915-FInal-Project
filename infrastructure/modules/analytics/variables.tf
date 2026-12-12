variable "job_name" {
  description = "Name of the Stream Analytics job"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group containing the analytics job"
  type        = string
}

variable "location" {
  description = "Azure deployment region"
  type        = string
}

variable "streaming_units" {
  description = "Processing capacity for Stream Analytics"
  type        = number
  default     = 1
}

variable "transformation_query" {
  description = "SQL query for processing fulfilled orders"
  type        = string
}

variable "tags" {
  description = "Resource tags"
  type        = map(string)
  default     = {}
}