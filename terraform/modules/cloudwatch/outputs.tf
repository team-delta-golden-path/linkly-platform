output "log_group_arns" {
  description = "Map of CloudWatch log group names to ARNs"
  value       = local.log_group_arns
}