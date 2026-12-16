output "sns_topic_arn" {
  description = "ARN of the budget alerts topic, used to send a test message."
  value       = aws_sns_topic.budget_alerts.arn
}
