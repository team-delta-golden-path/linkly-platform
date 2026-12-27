variable "service" {
  description = "Service name. The bucket is named linkly-<service>-<environment>-<account id>."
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

variable "type" {
  description = "Bucket type from the request form. versioned keeps old copies of every file, standard does not."
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["standard", "versioned"], var.type)
    error_message = "type must be standard or versioned."
  }
}

variable "force_destroy" {
  description = "Delete the bucket even if it still has files in it. True in dev and prod because we destroy both often to save cost. Set it to false for a long-lived prod."
  type        = bool
}

variable "tags" {
  description = "Tags for every resource. Should include Team, Service and CostCentre."
  type        = map(string)
}
