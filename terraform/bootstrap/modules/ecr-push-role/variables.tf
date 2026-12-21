variable "github_org" {
  description = "GitHub organisation name, used in the OIDC subject."
  type        = string
}

variable "github_org_id" {
  description = "GitHub organisation ID, used in the immutable OIDC subject."
  type        = string
}

variable "github_repos" {
  description = "Repos allowed to push images, as repo name to repo ID."
  type        = map(string)
}

variable "oidc_provider_arn" {
  description = "ARN of the GitHub OIDC provider in IAM."
  type        = string
}

variable "role_name" {
  description = "Name of the ECR push role."
  type        = string
  default     = "github-actions-ecr-push"
}

variable "tags" {
  description = "Tags added to every resource this module creates."
  type        = map(string)
  default     = {}
}

variable "permissions_boundary_arn" {
  description = "ARN of the permissions boundary attached to the publishing role."
  type        = string
  default     = null
}

variable "repository_names" {
  description = "Names of ECR repositories the role can access."
  type        = set(string)
  default     = ["*"]
}

variable "aws_region" {
  description = "AWS region containing the ECR repositories."
  type        = string
  default     = "*"
}