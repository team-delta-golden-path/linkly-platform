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

module "ecr_push_role" {
  source            = "./modules/ecr-push-role"
  github_org        = "team-delta-golden-path"
  github_org_id     = "362832112"
  oidc_provider_arn = module.github_oidc.oidc_provider_arn

  github_repos = {
    "linkly-service-template" = "1482667202"
    "test-repo"               = "1484794821"
  }

  tags = {
    Team       = "platform"
    Service    = "platform"
    CostCentre = "platform"
    Component  = "identity"
  }
}

module "ecr" {
  source                = "./modules/ecr"
  repository_names      = ["linkly-service-template"]
  tagged_images_to_keep = 10

  tags = {
    Team       = "platform"
    Service    = "platform"
    CostCentre = "platform"
    Component  = "registry"
  }
}