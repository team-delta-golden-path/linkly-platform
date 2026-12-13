output "target_group_arns" {
  description = "Map of Traefik entrypoint name (web, websecure) to its target group ARN."
  value       = local.target_group_arns
}