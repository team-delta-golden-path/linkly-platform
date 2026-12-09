output "github_actions_role_arn" {
  description = "Role ARN for GitHub Actions workflows (use as AWS_PLAN_ROLE_ARN)"
  value       = module.github_oidc.role_arn
}

output "ecr_push_role_arn" {
  description = "ARN of the ECR push role for image build workflows."
  value       = module.ecr_push_role.role_arn
}

output "github_actions_plan_role_arn" {
  description = "ARN of the read-only plan role for Terraform PR plans."
  value       = module.github_oidc.plan_role_arn
}
