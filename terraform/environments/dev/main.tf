module "cloudwatch" {
  source = "../../modules/cloudwatch"

  log_groups      = var.cloudwatch_log_groups
  cloudwatch_tags = var.cloudwatch_tags
}

module "vpc" {
  source = "../../modules/vpc"

  environment      = var.environment
  vpc_cidr         = var.vpc_cidr
  public_az_count  = var.public_az_count
  private_az_count = var.private_az_count
  vpc_tags         = var.vpc_tags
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
}
  