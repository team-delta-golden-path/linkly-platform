variable "cloudwatch_log_groups" {
  description = "CloudWatch log group names and retention periods"
  type        = map(number)
}

variable "cloudwatch_tags" {
  description = "Tags for CloudWatch resources"
  type        = map(string)
}