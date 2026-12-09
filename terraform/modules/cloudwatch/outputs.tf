output "application_log_group_arn" {
  value = aws_cloudwatch_log_group.application.arn
}

output "platform_log_group_arn" {
  value = var.create_platform_log_group ? aws_cloudwatch_log_group.platform[0].arn : null
}