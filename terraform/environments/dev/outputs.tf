# Outputs for this environment go here (Terraform standard module structure).
output "demo_svc_queue_url" {
  description = "Queue URL for demo-svc, used to test Pod Identity."
  value       = module.demo_svc_identity.queue_url
}

output "other_svc_queue_url" {
  description = "Queue URL for other-svc, used to test Pod Identity."
  value       = module.other_svc_identity.queue_url
}
