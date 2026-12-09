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
    "sts:*"
  ]
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "iam_actions" {
  type = list(string)
  default = [
    "iam:Get*",
    "iam:List*",
    "iam:CreateRole",
    "iam:DeleteRole",
    "iam:UpdateRole",
    "iam:TagRole",
    "iam:UntagRole",
    "iam:PutRolePolicy",
    "iam:DeleteRolePolicy",
    "iam:AttachRolePolicy",
    "iam:DetachRolePolicy",
    "iam:PutRolePermissionsBoundary",
    "iam:PassRole",
    "iam:CreatePolicy",
    "iam:DeletePolicy",
    "iam:CreatePolicyVersion",
    "iam:DeletePolicyVersion",
    "iam:TagPolicy",
    "iam:UntagPolicy",
    "iam:CreateServiceLinkedRole",
    "iam:CreateInstanceProfile",
    "iam:DeleteInstanceProfile",
    "iam:AddRoleToInstanceProfile",
    "iam:RemoveRoleFromInstanceProfile",
    "iam:TagInstanceProfile",
    "iam:CreateOpenIDConnectProvider",
    "iam:DeleteOpenIDConnectProvider",
    "iam:TagOpenIDConnectProvider"
  ]
}
