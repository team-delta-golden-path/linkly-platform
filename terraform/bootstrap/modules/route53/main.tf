resource "aws_route53_zone" "delta" {
  name    = var.zone_name
  comment = "Linkly platform zone, delegated from ${var.parent_domain_name}"

  lifecycle {
    prevent_destroy = true
  }

  tags = merge(var.tags, { Name = var.zone_name })
}

# Temporary record to prove delegation works. Remove once checked.
resource "aws_route53_record" "delegation_test" {
  zone_id = aws_route53_zone.delta.zone_id
  name    = "test.${var.zone_name}"
  type    = "TXT"
  ttl     = 60
  records = ["delegation-ok"]
}