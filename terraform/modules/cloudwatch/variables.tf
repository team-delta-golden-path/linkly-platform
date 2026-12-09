variable "environment" {
    type = string
}

variable "dev_retention_days" {
  type    = number
  default = 3
}

variable "prod_retention_days" {
  type    = number
  default = 14
}

variable "platform_log_group_name" {
  type    = string
  default = "/linkly/platform"
}

variable "platform_retention_days" {
  type    = number
  default = 7
}

variable "create_platform_log_group" {
    type = bool 
    default = false
}