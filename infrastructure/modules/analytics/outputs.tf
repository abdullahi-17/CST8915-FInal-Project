output "job_id" {
  description = "Stream Analytics job resource ID"
  value       = azurerm_stream_analytics_job.main.id
}

output "job_name" {
  description = "Stream Analytics job name"
  value       = azurerm_stream_analytics_job.main.name
}