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

variable "vpc_tags" {
  type        = map(string)
}