module "github_repository" {
  source   = "../modules/github-repo"
  for_each = local.services

  repository_name = each.key
  team            = each.value.team
}

module "ecr_push_role" {
  source   = "../bootstrap/modules/ecr-push-role"
  for_each = local.publishing_roles

  github_org               = var.github_organisation
  github_org_id            = local.github_org_id
  github_repos             = each.value.github_repos
  oidc_provider_arn        = local.oidc_provider_arn
  permissions_boundary_arn = local.permissions_boundary_arn
  role_name                = each.value.role_name
  repository_names         = each.value.repository_names
  aws_region               = "eu-west-2"
  tags                     = each.value.tags
}