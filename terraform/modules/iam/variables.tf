variable "cluster_role_name" {
  description = "Name of the EKS cluster IAM role"
  type        = string
  default     = "linkly-eks-cluster-role"
}

variable "eks_node_role_name" {
  description = "Name of the EKS node IAM role"
  type        = string
  default     = "linkly-eks-node-role"
}

variable "iam_tags" {
  description = "Tags to apply to IAM resources"
  type        = map(string)
}

variable "environment" {
  description = "Environment it's being deployed to"
  type        = string
}