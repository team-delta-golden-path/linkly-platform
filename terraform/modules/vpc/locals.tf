locals {
  public_subnets = {
    for i, az in data.aws_availability_zones.available.names : az => i
    if i < var.public_az_count
  }

  private_subnets = {
    for i, az in data.aws_availability_zones.available.names : az => i
    if i < var.private_az_count
  }

  public_subnet_ids  = [for subnet in aws_subnet.public : subnet.id]
  private_subnet_ids = [for subnet in aws_subnet.private : subnet.id]

  is_prod = var.environment == "prod"

  nlb_egress_rules = var.environment == "prod" ? toset(["traefik"]) : toset([])

}

