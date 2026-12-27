variable "service" {
  description = "Service that gets a database on the shared server."
  type        = string
}

variable "environment" {
  description = "Environment the service runs in, dev or prod."
  type        = string
}

variable "tags" {
  description = "Tags for every resource. Should include Team, Service and CostCentre."
  type        = map(string)
}
