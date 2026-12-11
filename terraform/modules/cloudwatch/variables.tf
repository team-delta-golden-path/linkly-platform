variable "log_groups" {
  description = "Map of CloudWatch log group names to retention periods in days"
  type        = map(number)
}

variable "cloudwatch_tags" {
  description = "Tags to apply to CloudWatch log groups"
  type        = map(string)
}