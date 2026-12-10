variable "repository_names" {
  description = "ECR repository to create, one per service. Each name must match the service's GitHub repo name."
  type        = set(string)

  validation {
    condition     = alltrue([for name in var.repository_names : can(regex("^[a-z0-9][a-z0-9._-]*$"), name)])
    error_message = "Repository names must be lowercase and match the GitHub repo name, for example linkly-service-template."
  }
}

variable "tags" {
  type    = map(string)
  default = {}
}
