locals {
  certificate_domains = {
    for environment in var.environments :
    environment => "*.${environment}.${var.domain_name}"
  }

  validation_records = {
    for environment, certificate in aws_acm_certificate.this :
    environment => one(certificate.domain_validation_options)
  }

  certificate_arns = {
    for environment, certificate in aws_acm_certificate_validation.this :
    environment => certificate.certificate_arn
  }
}