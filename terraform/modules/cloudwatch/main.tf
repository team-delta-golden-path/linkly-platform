resource "aws_cloudwatch_log_group" "application" {
  name              = "/linkly/${var.environment}/application"
  retention_in_days = var.environment == "prod" ? var.prod_retention_days : var.dev_retention_days
}

resource "aws_cloudwatch_log_group" "platform" {
  count             = var.create_platform_log_group ? 1 : 0
  name              = var.platform_log_group_name
  retention_in_days = var.platform_retention_days
}