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

variable "fifo_queue" {
  description = "Make the service queue FIFO, which keeps messages in order. Choose it when the service is created: changing it later recreates the queue and loses its messages."
  type        = bool
  default     = false
}
