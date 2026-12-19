variable "cloudwatch_log_groups" {
  description = "CloudWatch log group names and retention periods"
  type        = map(number)
}

variable "cloudwatch_tags" {
  description = "Tags for CloudWatch resources"
  type        = map(string)
}

variable "environment" {
  description = "Deployment environment for the VPC and its associated resources."
  type        = string
}

variable "vpc_cidr" {
  description = "IPv4 CIDR block assigned to the VPC."
  type        = string
}

variable "public_az_count" {
  description = "Number of Availability Zones in which to create public subnets."
  type        = number
}

variable "private_az_count" {
  description = "Number of Availability Zones in which to create private subnets."
  type        = number
}

variable "vpc_tags" {
  description = "Map of tags applied to resources provisioned by the VPC module."
  type        = map(string)
}

variable "iam_tags" {
  description = "Map of tags applied to resources provisioned by the IAM module."
  type        = map(string)
}

variable "nlb_tags" {
  description = "Map of tags applied to resources provisioned by the NLB module."
  type        = map(string)
}

variable "domain_name" {
  description = "Platform domain. Every service gets <service>.<domain_name>"
  type        = string
}

variable "permissions_boundary_arn" {
  description = "ARN of the permissions boundary the pipeline requires on every role it creates"
  type        = string
}

variable "cluster_name" {
  description = "Name of the EKS cluster. Must differ from prod because both share one AWS account"
  type        = string
}

variable "access_entries" {
  description = "IAM principals and their associated EKS access policies"

  type = map(object({
    principal_arn = string
    policy_arn    = string
    access_scope  = string
    namespaces    = optional(list(string))
  }))
}

variable "eks_tags" {
  description = "Tags to apply to EKS resources"
  type        = map(string)
}

variable "tailscale_auth_key_secret_name" {
  description = "Secrets Manager secret holding the Tailscale auth key for the subnet router"
  type        = string
}

variable "tailscale_router_tags" {
  description = "Tags for the Tailscale subnet router resources"
  type        = map(string)
}

variable "services" {
  description = "Services in this environment. queue = true gives the service its own SQS queue and AWS role"

  type = map(object({
    team        = string
    cost_centre = string
    queue       = optional(bool, false)
    fifo_queue  = optional(bool, false)
  }))
}
