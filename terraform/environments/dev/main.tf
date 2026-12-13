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
  source      = "../../modules/iam"
  iam_tags    = var.iam_tags
  environment = var.environment
}