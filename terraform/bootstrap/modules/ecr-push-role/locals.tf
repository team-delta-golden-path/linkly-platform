locals {
  account_id = data.aws_caller_identity.current.account_id

  allowed_subs = [
    for repo, id in var.github_repos :
    "repo:${var.github_org}@${var.github_org_id}/${repo}@${id}:ref:refs/heads/main"
  ]

  repository_arns = [
    for repository in var.repository_names :
    "arn:aws:ecr:${var.aws_region}:${local.account_id}:repository/${repository}"
  ]
}