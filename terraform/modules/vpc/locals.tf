locals {
  public_subnets = {
    for i, az in data.aws_availability_zones.available.names : az => i
    if i < var.public_az_count
  }

  private_subnets = {
    for i, az in data.aws_availability_zones.available.names : az => i
    if i < var.private_az_count
  }
}
#testing pipeline