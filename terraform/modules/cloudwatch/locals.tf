locals {
  platform_log_group_arn = var.create_platform_log_group ? aws_cloudwatch_log_group.platform[0].arn : null
}