variable "github_org" {
  type = string
}

variable "github_org_id" {
  type = string
}

variable "github_repos" {
  type = map(string)
}

variable "role_name" {
  type    = string
  default = "github-actions-pipeline"
}

variable "boundary_name" {
  type    = string
  default = "pipeline-permissions-boundary"
}

variable "allowed_services" {
  type = list(string)
  default = [
    "ec2:*",
    "eks:*",
    "ecr:*",
    "s3:*",
    "sqs:*",
    "dynamodb:*",
    "elasticloadbalancing:*",
    "autoscaling:*",
    "route53:*",
    "acm:*",
    "logs:*",
    "cloudwatch:*",
    "kms:*",
    "secretsmanager:*",
    "ssm:*",
    "iam:*",
    "sts:*"
  ]
}

variable "tags" {
  type    = map(string)
  default = {}
}