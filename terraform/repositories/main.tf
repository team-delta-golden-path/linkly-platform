module "github_repository" {
  source   = "../modules/github-repo"
  for_each = local.services

  repository_name = each.key
  team            = each.value.team
}