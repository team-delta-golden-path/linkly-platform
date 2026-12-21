resource "github_repository" "this" {
  name       = var.repository_name
  visibility = "private"

  has_issues   = true
  has_projects = false
  has_wiki     = false

  auto_init              = false
  delete_branch_on_merge = true

  allow_merge_commit = false
  allow_squash_merge = true
  allow_rebase_merge = false
}

resource "github_team_repository" "this" {
  team_id    = data.github_team.service.id
  repository = github_repository.this.name
  permission = "push"
}