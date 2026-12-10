variable "repository_names" {
  description = "ECR repository to create, one per service. Each name must match the service's GitHub repo name."
  type        = set(string)

  validation {
    condition     = alltrue([for name in var.repository_names : can(regex("^[a-z0-9][a-z0-9._-]*$", name))])
    error_message = "Repository names must be lowercase and match the GitHub repo name, for example linkly-service-template."
  }
}

variable "tags" {
  description = "Tags added to every resource this module creates."
  type        = map(string)
  default     = {}
}

variable "tagged_images_to_keep" {
  description = "value"
  type        = number

  validation {
    condition     = var.tagged_images_to_keep >= 10
    error_message = "Keep at least 10 tagged images so images still running in dev or prod are not expired."
  }
}
