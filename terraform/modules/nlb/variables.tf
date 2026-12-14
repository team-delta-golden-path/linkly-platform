variable "vpc_id" {
  description = "ID of the VPC."
  type        = string
}

variable "nlb_security_group_id" {
  description = "ID of the Network Load Balancer security group."
  type        = string
}

variable "public_subnet_ids" {
  description = "IDs of the public subnets."
  type        = list(string)
}

variable "environment" {
  description = "Deployment environment for the NLB and its associated resources."
  type        = string
}

variable "nlb_tags" {
  description = "Map of tags applied to resources provisioned by the NLB module."
  type        = map(string)
}

variable "cluster_name" {
  description = "Name of the EKS cluster, used to tag target groups for TargetGroupBinding."
  type        = string
  default     = null
}