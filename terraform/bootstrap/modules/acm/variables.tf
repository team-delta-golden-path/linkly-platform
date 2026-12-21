variable "domain_name" {
  description = "Base domain for wildcard certificates"
  type        = string
}

variable "environments" {
  description = "Environments requiring wildcard certificates"
  type        = set(string)
  default     = ["dev", "prod"]
}

variable "hosted_zone_id" {
  description = "Route 53 hosted zone ID for DNS validation"
  type        = string
}

variable "tags" {
  description = "Tags applied to ACM certificates"
  type        = map(string)
  default     = {}
}