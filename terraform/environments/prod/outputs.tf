# Outputs for this environment go here (Terraform standard module structure).
output "service_queue_urls" {
  description = "Queue URL for each service that asked for one."
  value       = { for name, queue in module.queue : name => queue.queue_url }
}
