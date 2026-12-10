variable "environment" {
  type        = string
}

variable "vpc_cidr" {
  type        = string
}

variable "public_az_count" {
  type        = number
}

variable "private_az_count" {
  type        = number
}

variable "nlb_sg_name" {
  type        = string
  default     = "linkly-nlb-sg"
}

variable "eks_nodes_sg_name" {
  type        = string
  default     = "linkly-eks-nodes-sg"
}

variable "vpc_tags" {
  type        = map(string)
}