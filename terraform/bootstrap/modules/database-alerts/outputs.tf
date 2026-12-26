output "topic_arn" {
  description = "ARN of the topic database alarms are sent to."
  value       = aws_sns_topic.database_alerts.arn
}
