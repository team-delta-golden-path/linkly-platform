variable "limit_amount" {
  description = "Monthly budget in USD."
  type        = string
  default     = "180"
}

variable "slack_team_id" {
  description = "Slack workspace ID authorised with Amazon Q Developer."
  type        = string
}

variable "slack_channel_id" {
  description = "Slack channel ID the alerts are posted to."
  type        = string
}

variable "permissions_boundary_arn" {
  description = "Permissions boundary attached to the Amazon Q Developer role."
  type        = string
}

variable "tags" {
  description = "Tags added to every resource this module creates."
  type        = map(string)
  default     = {}
}
