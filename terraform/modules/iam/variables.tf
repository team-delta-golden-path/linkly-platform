variable "iam_tags" {
  description = "Tags to apply to IAM resources"
  type        = map(string)
}

variable "environment" {
  description = "Environment it's being deployed to"
  type        = string
}

variable "route53_zone_arn" {
  description = "ARN of the Route 53 hosted zone cert-manager creates DNS-01 challenge records in"
  type        = string
}