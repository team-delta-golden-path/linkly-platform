output "role_arn" {
  description = "ARN of the apply role (main branch only)."
  value       = aws_iam_role.pipeline.arn
}

output "boundary_arn" {
  description = "ARN of the pipeline permissions boundary."
  value       = aws_iam_policy.boundary.arn
}

output "oidc_provider_arn" {
  description = "ARN of the GitHub OIDC provider."
  value       = aws_iam_openid_connect_provider.github.arn
}

output "plan_role_arn" {
  description = "ARN of the read-only plan role for pull requests."
  value       = aws_iam_role.plan.arn
}

output "check_running_role_arn" {
  description = "ARN of the read-only role used by the check-running workflow."
  value       = aws_iam_role.check_running.arn
}
