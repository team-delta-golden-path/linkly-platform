output "delta_zone_id" {
  description = "ID of the delta.tm-ibrahimali.com hosted zone."
  value       = aws_route53_zone.delta.zone_id
}

output "delta_name_servers" {
  description = "Name servers for delta.tm-ibrahimali.com. Add these as the delta NS record in the parent zone."
  value       = aws_route53_zone.delta.name_servers
}