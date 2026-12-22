resource "aws_acm_certificate" "this" {
  for_each = local.certificate_domains

  domain_name       = each.value
  validation_method = "DNS"
  key_algorithm     = "RSA_2048"

  lifecycle {
    create_before_destroy = true
    prevent_destroy       = true
  }

  tags = merge(var.tags, {
    Environment = split("-", each.key)[0]
    Name        = "linkly-acm-${each.key}"
  })
}

resource "aws_route53_record" "validation" {
  for_each = local.certificate_domains

  zone_id = var.hosted_zone_id
  name    = local.validation_records[each.key].resource_record_name
  type    = local.validation_records[each.key].resource_record_type
  records = [local.validation_records[each.key].resource_record_value]
  ttl     = 300
}

resource "aws_acm_certificate_validation" "this" {
  for_each = local.certificate_domains

  certificate_arn = aws_acm_certificate.this[each.key].arn

  validation_record_fqdns = [
    aws_route53_record.validation[each.key].fqdn
  ]
}