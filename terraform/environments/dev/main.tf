module "vpc" {
  source = "../../modules/vpc"

  environment      = var.environment
  vpc_cidr         = var.vpc_cidr
  public_az_count  = var.public_az_count
  private_az_count = var.private_az_count
  vpc_tags             = var.vpc_tags
}