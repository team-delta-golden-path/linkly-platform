resource "aws_cloudwatch_log_group" "main" {
  for_each = var.log_groups

  name              = each.key
  retention_in_days = each.value

  tags = var.cloudwatch_tags
}