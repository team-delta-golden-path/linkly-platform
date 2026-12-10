locals {
  log_group_arns = {
    for name, group in aws_cloudwatch_log_group.main : name => group.arn
  }
}