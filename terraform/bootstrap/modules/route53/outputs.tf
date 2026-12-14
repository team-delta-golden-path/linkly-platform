output "delta_zone_id" {
  value = aws_route53_zone.delta.zone_id
}

output "delta_name_servers" {
  value = aws_route53_zone.delta.name_servers
}