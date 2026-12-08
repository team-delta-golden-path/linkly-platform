variable "environment" {
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "Environment must be either dev or prod."
  }
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "nlb_sg_name" {
  type    = string
  default = "linkly-nlb-sg"
}

variable "eks_nodes_sg_name" {
  type    = string
  default = "linkly-eks-nodes-sg"
}