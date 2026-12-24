locals {
  account_id          = data.aws_caller_identity.current.account_id
  boundary_arn        = "arn:aws:iam::${local.account_id}:policy/${var.boundary_name}"
  apply_subs          = [for repo, id in var.github_repos : "repo:${var.github_org}@${var.github_org_id}/${repo}@${id}:ref:refs/heads/main"]
  plan_subs           = [for repo, id in var.github_repos : "repo:${var.github_org}@${var.github_org_id}/${repo}@${id}:pull_request"]
  role_arn            = "arn:aws:iam::${local.account_id}:role/${var.role_name}"
  pipeline_policy_arn = "arn:aws:iam::${local.account_id}:policy/${var.role_name}-permissions"
  state_object_arns   = [for arn in var.state_bucket_arns : "${arn}/*"]
  state_lock_arns     = [for arn in var.state_bucket_arns : "${arn}/*.tflock"]
  protected_role_arns = [
    local.role_arn,
    "arn:aws:iam::${local.account_id}:role/${var.role_name}-plan",
    "arn:aws:iam::${local.account_id}:role/linkly-check-running"
  ]
  service_bucket_arns = [
    "arn:aws:s3:::linkly-*-dev-*",
    "arn:aws:s3:::linkly-*-dev-*/*",
    "arn:aws:s3:::linkly-*-prod-*",
    "arn:aws:s3:::linkly-*-prod-*/*"
  ]
}
