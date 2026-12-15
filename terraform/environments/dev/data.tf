data "aws_route53_zone" "platform" {
  name = var.domain_name
}

data "aws_secretsmanager_secret_version" "argocd_github_app" {
  secret_id = "linkly/argocd-github-app"
}
