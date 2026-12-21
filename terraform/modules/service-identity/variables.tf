variable "service" {
  description = "Service name. Also the Kubernetes service account name the shared Helm chart creates."
  type        = string
}

variable "environment" {
  description = "Environment the service runs in, dev or prod."
  type        = string
}

variable "cluster_name" {
  description = "Name of the EKS cluster the service runs on."
  type        = string
}

variable "permissions_boundary_arn" {
  description = "Permissions boundary attached to the service role."
  type        = string
}

variable "tags" {
  description = "Tags for every resource. Should include Team, Service and CostCentre."
  type        = map(string)
}

variable "resource_policies" {
  description = "IAM policy statements granting access to provisioned service resources."

  type = map(list(object({
    Effect   = string
    Action   = list(string)
    Resource = list(string)
  })))

  default = {}
}
