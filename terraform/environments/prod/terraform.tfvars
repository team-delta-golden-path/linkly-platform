environment      = "prod"
vpc_cidr         = "10.0.0.0/16"
public_az_count  = 3
private_az_count = 3

vpc_tags = {
  Team       = "Platform"
  Service    = "Networking"
  CostCentre = "Platform"
}