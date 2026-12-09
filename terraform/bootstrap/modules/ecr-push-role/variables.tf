variable "github_org" {
  type = string
}

variable "github_org_id" {
  type = string
}

variable "github_repos" {
  type = map(string)
}

variable "oidc_provider_arn" {
  type = string
}

variable "role_name" {
  type    = string
  default = "github-actions-ecr-push"
}

variable "tags" {
  type    = map(string)
  default = {}
}
