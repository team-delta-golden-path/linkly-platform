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

variable "nlb_sg_name" {
  description = "Base name of the Network Load Balancer security group."
  type        = string
  default     = "linkly-nlb-sg"
}

variable "eks_nodes_sg_name" {
  description = "Base name of the EKS worker node security group."
  type        = string
  default     = "linkly-eks-nodes-sg"
}

variable "vpc_tags" {
  description = "Map of tags applied to resources provisioned by the VPC module."
  type        = map(string)
}

variable "cluster_security_group_id" {
  description = "ID of the EKS-managed cluster security group"
  type        = string
}

variable "cluster_security_group_id" {
  description = "Security group ID of the EKS cluster"
  type        = string
  default     = null
}