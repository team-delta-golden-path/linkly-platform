variable "function_name" {
  description = "Name of the platform dispatcher Lambda function."
  type        = string
  default     = "linkly-platform-dispatcher"
}

variable "secret_name" {
  description = "Name of the Secrets Manager secret containing GitHub App credentials."
  type        = string
  default     = "linkly/bootstrap/platform-dispatcher"
}

variable "github_organisation" {
  description = "GitHub organisation receiving repository dispatch events."
  type        = string
  default     = "team-delta-golden-path"
}

variable "github_repository" {
  description = "GitHub repository receiving image-ready dispatch events."
  type        = string
  default     = "linkly-platform"
}

variable "permissions_boundary_arn" {
  description = "ARN of the IAM permissions boundary attached to the Lambda execution role."
  type        = string
}

variable "log_retention_days" {
  description = "Number of days to retain Lambda execution logs in CloudWatch."
  type        = number
  default     = 14
}

variable "tags" {
  description = "Map of tags applied to platform dispatcher resources."
  type        = map(string)
}