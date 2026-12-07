module "s3" {
  source             = "./modules/s3"
  state_bucket_names = var.state_bucket_names
}

module "github_oidc" {
  source        = "./modules/github-oidc"
  github_org    = "team-delta-golden-path"
  github_org_id = "362832112"

  github_repos = {
    "linkly-platform" = "1483654082"
  }

  tags = {
    Team       = "platform"
    Service    = "platform"
    CostCentre = "platform"
    Component  = "identity"
  }
}
