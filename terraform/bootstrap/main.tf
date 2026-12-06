module "s3" {
  source             = "./modules/s3"
  state_bucket_names = var.state_bucket_names
}

module "github_oidc" {
  source       = "./modules/github-oidc"
  github_org   = "team-delta-golden-path"
  github_repos = ["linkly-platform", "linkly-golden-path"]

  tags = {
    Team       = "platform"
    Component  = "identity"
  }
}
