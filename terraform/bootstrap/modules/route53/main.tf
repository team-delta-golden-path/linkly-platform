resource "aws_route53_zone" "delta" {
  name    = var.zone_name
  comment = "Linkly platform zone, delegated from ${var.parent_domain_name}"

  lifecycle {
    prevent_destroy = true
  }

  tags = merge(var.tags, { Name = var.zone_name })
}