resource "aws_secretsmanager_secret" "login" {
  name                    = "linkly/${var.environment}/services/${var.service}/postgres"
  description             = "Login for ${var.service} on the shared Postgres server. Filled in by scripts/shared-database.sh."
  recovery_window_in_days = 0

  tags = var.tags
}
