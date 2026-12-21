output "db_endpoint" {
  description = "Hostname the service connects to."
  value       = aws_db_instance.this.address
}

output "db_port" {
  description = "Port the database listens on."
  value       = aws_db_instance.this.port
}

output "db_name" {
  description = "Name of the database created for the service."
  value       = aws_db_instance.this.db_name
}

output "secret_arn" {
  description = "ARN of the Secrets Manager secret holding the username and password. External Secrets reads it into the cluster."
  value       = aws_db_instance.this.master_user_secret[0].secret_arn
}

output "security_group_id" {
  description = "ID of the database security group."
  value       = aws_security_group.this.id
}

output "policy_json" {
  description = "IAM policy that lets a service read this database's secret only. The service role attaches it."
  value       = data.aws_iam_policy_document.access.json
}
