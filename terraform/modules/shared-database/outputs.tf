output "secret_arn" {
  description = "ARN of the secret holding the service's username and password."
  value       = aws_secretsmanager_secret.login.arn
}
