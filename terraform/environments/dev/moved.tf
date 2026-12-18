moved {
  from = module.demo_svc_identity
  to   = module.service_identity["demo-svc"]
}

moved {
  from = module.other_svc_identity
  to   = module.service_identity["other-svc"]
}
# TEAMDELTA-101: the Tailscale router's security group and rules moved into the VPC module.
# These tell Terraform it's the same security group, so it updates state instead of destroying and recreating it.
# Safe to delete once this has been applied to dev.

moved {
  from = module.tailscale_subnet_router.aws_security_group.this
  to   = module.vpc.aws_security_group.tailscale_router
}

moved {
  from = module.tailscale_subnet_router.aws_vpc_security_group_egress_rule.https
  to   = module.vpc.aws_vpc_security_group_egress_rule.tailscale_router_https
}

moved {
  from = module.tailscale_subnet_router.aws_vpc_security_group_egress_rule.udp
  to   = module.vpc.aws_vpc_security_group_egress_rule.tailscale_router_udp
}

moved {
  from = module.tailscale_subnet_router.aws_vpc_security_group_ingress_rule.cluster_from_router
  to   = module.vpc.aws_vpc_security_group_ingress_rule.cluster_from_tailscale_router
}
