cloudwatch_log_groups = {
  "/linkly/dev/application" = 3
}

cloudwatch_tags = {
  Team       = "platform"
  Service    = "logging"
  CostCentre = "platform"
}

environment      = "dev"
vpc_cidr         = "10.1.0.0/16"
public_az_count  = 1
private_az_count = 2

vpc_tags = {
  Team       = "platform"
  Service    = "networking"
  CostCentre = "platform"
}

iam_tags = {
  Team       = "platform"
  Service    = "platform"
  CostCentre = "platform"
  Component  = "iam"
}

nlb_tags = {
  Team       = "platform"
  Service    = "platform"
  CostCentre = "platform"
  Component  = "loadbalancer"
}

domain_name = "delta.tm-ibrahimali.com"

permissions_boundary_arn = "arn:aws:iam::338598051212:policy/pipeline-permissions-boundary"