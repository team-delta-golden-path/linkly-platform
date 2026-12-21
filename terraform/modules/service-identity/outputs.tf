output "role_arn" {
  description = "ARN of the service role."
  value       = aws_iam_role.this.arn
}
