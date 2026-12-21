output "certificate_arns" {
  description = "Validated ACM certificate ARNs per environment"
  value       = local.certificate_arns
}