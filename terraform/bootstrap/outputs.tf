output "github_actions_role_arn" {
  description = "Role ARN for GitHub Actions workflows (use as AWS_PLAN_ROLE_ARN)"
  value       = module.github_oidc.role_arn
}
