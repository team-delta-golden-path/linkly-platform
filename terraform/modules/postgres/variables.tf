variable "service" {
  description = "Service name. The database is named <service>-<environment>."
  type        = string
}

variable "environment" {
  description = "Environment the service runs in, dev or prod."
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "size" {
  description = "Database size from the request form: small (db.t4g.micro), medium (db.t4g.medium) or large (db.t4g.large)."
  type        = string
  default     = "small"

  validation {
    condition     = contains(["small", "medium", "large"], var.size)
    error_message = "size must be small, medium or large."
  }
}

variable "vpc_id" {
  description = "VPC the database runs in."
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnets for the database. Never public subnets."
  type        = list(string)
}

variable "allowed_security_group_id" {
  description = "Security group of the cluster nodes. Only this group can connect on port 5432."
  type        = string
}

variable "deletion_protection_enabled" {
  description = "Stop the database being deleted until this is switched off."
  type        = bool
}

variable "final_snapshot_enabled" {
  description = "Take a final snapshot before the database is deleted. Off in dev and prod because we destroy both often to save cost. Turn it on for a long-lived prod."
  type        = bool
}

variable "tags" {
  description = "Tags for every resource. Should include Team, Service and CostCentre."
  type        = map(string)
}

variable "alarm_topic_arn" {
  description = "SNS topic the database alarms are sent to."
  type        = string
}

variable "multi_az" {
  description = "Keep a standby copy in another availability zone. AWS switches to it if the main one fails."
  type        = bool
  default     = false
}
