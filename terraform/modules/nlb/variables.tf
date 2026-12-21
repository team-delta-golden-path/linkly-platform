variable "vpc_id" {
  description = "ID of the VPC"
  type        = string
}

variable "nlb_security_group_id" {
  description = "Security group ID for the Network Load Balancer"
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnet IDs for the Network Load Balancer"
  type        = list(string)
}

variable "environment" {
  description = "Deployment environment"
  type        = string
}

variable "nlb_tags" {
  description = "Tags to apply to NLB resources"
  type        = map(string)
}

variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
}

variable "certificate_arn" {
  description = "ARN of the public ACM certificate used for TLS termination"
  type        = string
}