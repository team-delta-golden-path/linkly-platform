variable "service" {
  description = "Service name. The table is named <service>-<environment>."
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
  description = "Table size from the request form. Caps reads and writes per second at 100 (small), 1000 (medium) or 4000 (large)."
  type        = string
  default     = "small"

  validation {
    condition     = contains(["small", "medium", "large"], var.size)
    error_message = "size must be small, medium or large."
  }
}

variable "point_in_time_recovery_enabled" {
  description = "Keep 35 days of continuous backups so the table can be restored to any second. Off in dev and prod because we destroy both often to save cost. Turn it on for a long-lived prod."
  type        = bool
}

variable "tags" {
  description = "Tags for every resource. Should include Team, Service and CostCentre."
  type        = map(string)
}
