module "cloudwatch" {
  source = "../../modules/cloudwatch"

  log_groups      = var.cloudwatch_log_groups
  cloudwatch_tags = var.cloudwatch_tags
}

module "vpc" {
  source = "../../modules/vpc"

  environment               = var.environment
  vpc_cidr                  = var.vpc_cidr
  public_az_count           = var.public_az_count
  private_az_count          = var.private_az_count
  vpc_tags                  = var.vpc_tags
  cluster_security_group_id = module.eks.cluster_security_group_id
}

module "iam" {
  source = "../../modules/iam"

  iam_tags                 = var.iam_tags
  environment              = var.environment
  route53_zone_arn         = data.aws_route53_zone.platform.arn
  permissions_boundary_arn = var.permissions_boundary_arn
}

module "nlb" {
  source = "../../modules/nlb"

  environment           = var.environment
  vpc_id                = module.vpc.vpc_id
  public_subnet_ids     = module.vpc.public_subnet_ids
  nlb_security_group_id = module.vpc.nlb_security_group_id
  nlb_tags              = var.nlb_tags
  cluster_name          = module.eks.cluster_name
}

module "eks" {
  source = "../../modules/eks"

  cluster_name       = var.cluster_name
  cluster_role_arn   = module.iam.cluster_role_arn
  node_role_arn      = module.iam.node_role_arn
  private_subnet_ids = module.vpc.private_subnet_ids
  access_entries     = var.access_entries
  eks_tags           = var.eks_tags
  addon_role_arns    = module.iam.addon_role_arns

  # Dev runs on our own spot pool (TEAMDELTA-99), so general-purpose is off
  node_pools = ["system"]

  # Public so GitHub-hosted runners can reach the API for Helm installs (TEAMDELTA-88).
  # Every request still needs AWS sign-in and an EKS access entry.
  # GitHub's runner addresses change too often to list, so any address is allowed.
  endpoint_public_access = true
  public_access_cidrs    = ["0.0.0.0/0"]

  depends_on = [module.iam]
}

module "demo_svc_identity" {
  source = "../../modules/service-identity"

  service                  = "demo-svc"
  environment              = var.environment
  cluster_name             = module.eks.cluster_name
  permissions_boundary_arn = var.permissions_boundary_arn

  tags = {
    Team       = "platform"
    Service    = "demo-svc"
    CostCentre = "platform"
  }
}

module "other_svc_identity" {
  source = "../../modules/service-identity"

  service                  = "other-svc"
  environment              = var.environment
  cluster_name             = module.eks.cluster_name
  permissions_boundary_arn = var.permissions_boundary_arn

  tags = {
    Team       = "platform"
    Service    = "other-svc"
    CostCentre = "platform"
  }
}

module "tailscale_subnet_router" {
  source = "../../modules/tailscale-subnet-router"

  environment               = var.environment
  vpc_id                    = module.vpc.vpc_id
  vpc_cidr                  = var.vpc_cidr
  subnet_id                 = module.vpc.private_subnet_ids[0]
  cluster_security_group_id = module.eks.cluster_security_group_id
  auth_key_secret_name      = var.tailscale_auth_key_secret_name
  permissions_boundary_arn  = var.permissions_boundary_arn
  tags                      = var.tailscale_router_tags
}