output "application_log_group_arn" {
  value = aws_cloudwatch_log_group.application.arn
}

output "platform_log_group_arn" {
  value = local.platform_log_group_arn
}