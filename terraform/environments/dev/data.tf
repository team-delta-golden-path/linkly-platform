data "aws_route53_zone" "platform" {
  name = var.domain_name
}