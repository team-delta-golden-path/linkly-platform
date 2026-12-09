output "role_arn" {
  value = aws_iam_role.pipeline.arn
}

output "boundary_arn" {
  value = aws_iam_policy.boundary.arn
}

output "oidc_provider_arn" {
  value = aws_iam_openid_connect_provider.github.arn
}

output "plan_role_arn" {
  value = aws_iam_role.plan.arn
}
