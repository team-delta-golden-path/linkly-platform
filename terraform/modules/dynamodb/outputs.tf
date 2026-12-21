output "table_name" {
  description = "Name of the table."
  value       = aws_dynamodb_table.this.name
}

output "table_arn" {
  description = "ARN of the table."
  value       = aws_dynamodb_table.this.arn
}

output "policy_json" {
  description = "IAM policy that gives a service read and write access to this table only. The service role attaches it."
  value       = data.aws_iam_policy_document.access.json
}
