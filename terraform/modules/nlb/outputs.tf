output "target_group_arns" {
  description = "Map of Traefik entrypoint name (web, websecure) to its target group ARN."
  value       = local.target_group_arns
}

output "dns_name" {
  description = "DNS name of the NLB, used as the ExternalDNS target on Traefik's Gateway"
  value       = aws_lb.this.dns_name
}