variable "iam_tags" {
  description = "Tags to apply to IAM resources"
  type        = map(string)
}

variable "environment" {
  description = "Environment it's being deployed to"
  type        = string
}