module "s3" {
  source             = "./modules/s3"
  state_bucket_names = var.state_bucket_names
}

module "github_oidc" {
  source            = "./modules/github-oidc"
  github_org        = "team-delta-golden-path"
  github_org_id     = "362832112"
  state_bucket_arns = module.s3.state_bucket_arns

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
    "linkly-shortener"        = "1504289896"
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
  repository_names      = ["linkly-service-template", "linkly-shortener"]
  tagged_images_to_keep = 50

  tags = {
    Team       = "platform"
    Service    = "platform"
    CostCentre = "platform"
    Component  = "registry"
  }
}

module "route53" {
  source             = "./modules/route53"
  zone_name          = "delta.tm-ibrahimali.com"
  parent_domain_name = "tm-ibrahimali.com"

  tags = {
    Team       = "platform"
    Service    = "platform"
    CostCentre = "platform"
    Component  = "dns"
  }
}

module "people_access" {
  source            = "./modules/people-access"
  group_name        = "LinklyPlatformEngineers"
  state_bucket_arns = module.s3.state_bucket_arns

  tags = {
    Team       = "platform"
    Service    = "platform"
    CostCentre = "platform"
    Component  = "identity"
  }
}

module "budget_alerts" {
  source                   = "./modules/budget-alerts"
  slack_team_id            = "T0CP9UMJNMP"
  slack_channel_id         = "C0CPC2D28EN"
  permissions_boundary_arn = module.github_oidc.boundary_arn

  tags = {
    Team       = "platform"
    Service    = "platform"
    CostCentre = "platform"
    Component  = "finops"
  }
}

module "orchestration" {
  source = "./modules/dynamodb"

  tags = {
    Team       = "platform"
    CostCentre = "platform"
    Service    = "orchestration"
  }
}

module "platform_dispatcher" {
  source                   = "./modules/platform-dispatcher"
  permissions_boundary_arn = module.github_oidc.boundary_arn

  tags = {
    Team       = "platform"
    Service    = "orchestration"
    CostCentre = "platform"
    Component  = "event-dispatcher"
  }
}

module "acm" {
  source = "./modules/acm"

  domain_name    = "delta.tm-ibrahimali.com"
  hosted_zone_id = module.route53.delta_zone_id

  tags = {
    Team       = "platform"
    Service    = "platform"
    CostCentre = "platform"
    Component  = "certificates"
  }
}

module "database_alerts" {
  source                   = "./modules/database-alerts"
  slack_team_id            = "T0CP9UMJNMP"
  slack_channel_id         = "C0D0F0F679S"
  permissions_boundary_arn = module.github_oidc.boundary_arn

  tags = {
    Team       = "platform"
    Service    = "platform"
    CostCentre = "platform"
    Component  = "monitoring"
  }
}
