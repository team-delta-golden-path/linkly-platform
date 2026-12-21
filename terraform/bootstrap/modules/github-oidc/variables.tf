variable "github_org" {
  description = "GitHub organisation name, used in the OIDC subject."
  type        = string
}

variable "github_org_id" {
  description = "GitHub organisation ID, used in the immutable OIDC subject."
  type        = string
}

variable "github_repos" {
  description = "Repos allowed to assume the pipeline roles, as repo name to repo ID."
  type        = map(string)
}

variable "role_name" {
  description = "Name of the apply role used from main."
  type        = string
  default     = "github-actions-pipeline"
}

variable "boundary_name" {
  description = "Name of the permissions boundary attached to the pipeline roles and to roles they create."
  type        = string
  default     = "pipeline-permissions-boundary"
}

variable "allowed_services" {
  description = "Service actions the pipeline role and its boundary allow."
  type        = list(string)
  default = [
    "ec2:*",
    "eks:*",
    "ecr:*",
    "sqs:*",
    "dynamodb:*",
    "rds:*",
    "elasticloadbalancing:*",
    "autoscaling:*",
    "route53:*",
    "acm:*",
    "logs:*",
    "cloudwatch:*",
    "kms:*",
    "secretsmanager:*",
    "ssm:*",
    "sts:*",
    "eks-auth:AssumeRoleForPodIdentity"
  ]
}

variable "tags" {
  description = "Tags added to every resource this module creates."
  type        = map(string)
  default     = {}
}

variable "iam_actions" {
  description = "IAM actions the pipeline role and its boundary allow."
  type        = list(string)
  default = [
    "iam:Get*",
    "iam:List*",
    "iam:CreateRole",
    "iam:DeleteRole",
    "iam:UpdateRole",
    "iam:UpdateAssumeRolePolicy",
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

variable "state_bucket_arns" {
  description = "ARNs for the S3 Buckets containing the Terraform State"
  type        = list(string)
}
