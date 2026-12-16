variable "group_name" {
  description = "Name of the IAM group for the platform engineers."
  type        = string
}

variable "tags" {
  description = "Tags added to every resource this module creates."
  type        = map(string)
  default     = {}
}

variable "state_bucket_arns" {
  description = "ARNs of the Terraform state buckets the engineers can use."
  type        = list(string)
}

variable "allowed_services" {
  description = "AWS service actions the platform engineers can use."
  type        = list(string)
  default = [
    "eks:*",
    "ec2:*",
    "elasticloadbalancing:*",
    "autoscaling:*",
    "ecr:*",
    "route53:*",
    "acm:*",
    "cloudwatch:*",
    "logs:*",
    "secretsmanager:*",
    "ssm:*",
    "kms:*",
    "sqs:*",
    "dynamodb:*",
    "sts:*"
  ]
}
