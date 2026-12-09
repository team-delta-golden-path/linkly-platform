variable "environment" {
  type = string
}

variable "create_shared_roles" {
  type    = bool
  default = false
}

variable "cluster_role_name" {
  type    = string
  default = "linkly-eks-cluster"
}

variable "eks_node_role_name" {
  type    = string
  default = "linkly-eks-node"
}

variable "eso_role_name" {
  type    = string
  default = "linkly-eso"
}

variable "cert_manager_role_name" {
  type    = string
  default = "linkly-cert-manager"
}

variable "route53_hosted_zone_id" {
  type = string
}