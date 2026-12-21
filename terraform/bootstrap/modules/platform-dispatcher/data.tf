data "aws_secretsmanager_secret" "dispatcher" {
  name = var.secret_name
}

data "archive_file" "dispatcher" {
  type        = "zip"
  source_dir  = local.package_directory
  output_path = local.package_path
}