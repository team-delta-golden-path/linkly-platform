variable "environment" {
  description = "Environment the router serves (dev or prod), used in names"
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "vpc_id" {
  description = "ID of the VPC the router runs in"
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR the router advertises to the tailnet, for example 10.1.0.0/16"
  type        = string

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid IPv4 CIDR, for example 10.1.0.0/16."
  }
}

variable "subnet_id" {
  description = "Private subnet the router runs in. It reaches the internet through the NAT gateway"
  type        = string
}

variable "cluster_security_group_id" {
  description = "EKS cluster security group, opened on 443 to the router"
  type        = string
}

variable "auth_key_secret_name" {
  description = "Name of the Secrets Manager secret holding the Tailscale auth key. Created by hand, never by Terraform"
  type        = string
}

variable "instance_type" {
  description = "Graviton instance type for the router (the AMI is arm64). t4g.nano is too small: dnf runs out of memory installing Tailscale"
  type        = string
  default     = "t4g.micro"

  validation {
    condition     = contains(["t4g.micro", "t4g.small"], var.instance_type)
    error_message = "instance_type must be t4g.micro or t4g.small. The AMI is arm64, and t4g.nano runs out of memory during dnf install."
  }
}

variable "permissions_boundary_arn" {
  description = "ARN of the permissions boundary the pipeline requires on every role it creates"
  type        = string
}

variable "tags" {
  description = "Tags applied to every taggable resource in this module"
  type        = map(string)
}