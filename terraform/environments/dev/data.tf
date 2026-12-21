data "aws_route53_zone" "platform" {
  name = var.domain_name
}

data "aws_acm_certificate" "public" {
  domain   = "*.${var.environment}.${var.domain_name}"
  statuses = ["ISSUED"]
  types    = ["AMAZON_ISSUED"]
}