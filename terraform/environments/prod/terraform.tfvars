cloudwatch_log_groups = {
  "/linkly/prod/application" = 14
  "/linkly/platform"         = 7
}

cloudwatch_tags = {
  Team       = "platform"
  Service    = "logging"
  CostCentre = "platform"
}

environment      = "prod"
vpc_cidr         = "10.0.0.0/16"
public_az_count  = 3
private_az_count = 3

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