# trivy:ignore:AWS-0095 Alarm messages only hold database names, no secrets or customer data.
resource "aws_sns_topic" "database_alerts" {
  name = "linkly-database-alerts"
  tags = var.tags
}

resource "aws_sns_topic_policy" "database_alerts" {
  arn    = aws_sns_topic.database_alerts.arn
  policy = data.aws_iam_policy_document.topic.json
}

resource "aws_iam_role" "chatbot" {
  name                 = "linkly-database-alerts-chatbot"
  permissions_boundary = var.permissions_boundary_arn
  assume_role_policy   = data.aws_iam_policy_document.chatbot_trust.json
  tags                 = var.tags
}

resource "aws_chatbot_slack_channel_configuration" "database_alerts" {
  region                = "us-west-2"
  configuration_name    = "linkly-database-alerts"
  iam_role_arn          = aws_iam_role.chatbot.arn
  slack_team_id         = var.slack_team_id
  slack_channel_id      = var.slack_channel_id
  sns_topic_arns        = [aws_sns_topic.database_alerts.arn]
  guardrail_policy_arns = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]
  logging_level         = "ERROR"
  tags                  = var.tags
}
