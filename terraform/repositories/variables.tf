variable "github_organisation" {
  description = "GitHub organisation for service repositories"
  type        = string
  default     = "team-delta-golden-path"
}

variable "github_app_id" {
  description = "Repository provisioner GitHub App ID"
  type        = string
}

variable "github_app_installation_id" {
  description = "Repository provisioner GitHub App installation ID"
  type        = string
}

variable "github_app_private_key" {
  description = "Repository provisioner GitHub App private key"
  type        = string
  sensitive   = true
}