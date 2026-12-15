variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
}

variable "cluster_version" {
  description = "Kubernetes version"
  type        = string
  default     = "1.35"
}

variable "cluster_role_arn" {
  description = "ARN of the EKS cluster IAM role"
  type        = string
}

variable "node_role_arn" {
  description = "ARN of the EKS node IAM role"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for the EKS cluster"
  type        = list(string)
}

variable "endpoint_public_access" {
  description = "Whether public access to the EKS API is enabled"
  type        = bool
  default     = false
}

variable "public_access_cidrs" {
  description = "CIDR blocks permitted to access the public EKS API"
  type        = list(string)
  default     = []
}

variable "node_pools" {
  description = "Built-in EKS Auto Mode node pools"
  type        = list(string)
  default     = ["system", "general-purpose"]
}

variable "enabled_cluster_log_types" {
  description = "Enabled EKS control plane log types"
  type        = list(string)
  default     = ["api", "audit", "authenticator"]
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

variable "log_retention_in_days" {
  description = "Retention period for EKS control plane logs in days"
  type        = number
  default     = 7
}

variable "addon_role_arns" {
  description = "IAM role ARNs for the platform add-ons by name, from the IAM module, for their Pod Identity associations"
  type        = map(string)
}