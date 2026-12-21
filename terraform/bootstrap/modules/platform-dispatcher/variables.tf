variable "function_name" {
  type    = string
  default = "linkly-platform-dispatcher"
}

variable "secret_name" {
  type    = string
  default = "linkly/bootstrap/platform-dispatcher"
}

variable "github_organisation" {
  type    = string
  default = "team-delta-golden-path"
}

variable "github_repository" {
  type    = string
  default = "linkly-platform"
}

variable "permissions_boundary_arn" {
  type = string
}

variable "log_retention_days" {
  type    = number
  default = 14
}

variable "tags" {
  type = map(string)
}