output "role_arn" {
  description = "ARN of the service role."
  value       = aws_iam_role.this.arn
}

output "queue_url" {
  description = "URL of the service queue."
  value       = aws_sqs_queue.this.url
}
