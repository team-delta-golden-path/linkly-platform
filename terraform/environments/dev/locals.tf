locals {
  argocd_github_app = jsondecode(data.aws_secretsmanager_secret_version.argocd_github_app.secret_string)
}
