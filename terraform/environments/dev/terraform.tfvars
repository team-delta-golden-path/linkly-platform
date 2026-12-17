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

cluster_name = "linkly-eks-dev"

access_entries = {
  mosalem = {
    principal_arn = "arn:aws:iam::338598051212:user/MoSalem"
    policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
    access_scope  = "cluster"
  }

  mosayed = {
    principal_arn = "arn:aws:iam::338598051212:user/MoSayed"
    policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
    access_scope  = "cluster"
  }

  humdaan = {
    principal_arn = "arn:aws:iam::338598051212:user/Humdaan"
    policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
    access_scope  = "cluster"
  }

  roman = {
    principal_arn = "arn:aws:iam::338598051212:user/Roman"
    policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
    access_scope  = "cluster"
  }

  ibrahim = {
    principal_arn = "arn:aws:iam::338598051212:user/Ibrahim"
    policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
    access_scope  = "cluster"
  }

  github_actions_apply = {
    principal_arn = "arn:aws:iam::338598051212:role/github-actions-pipeline"
    policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
    access_scope  = "cluster"
  }

  github_actions_plan = {
    principal_arn = "arn:aws:iam::338598051212:role/github-actions-pipeline-plan"
    policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSAdminViewPolicy"
    access_scope  = "namespace"
    namespaces    = ["traefik", "cert-manager", "external-dns", "external-secrets", "fluent-bit", "kyverno", "node-pools"]
  }
}

eks_tags = {
  Team       = "platform"
  Service    = "platform"
  CostCentre = "platform"
  Component  = "compute"
}

tailscale_auth_key_secret_name = "linkly/dev/tailscale-auth-key"

tailscale_router_tags = {
  Team       = "platform"
  Service    = "platform"
  CostCentre = "platform"
  Component  = "remote-access"
}

services = {
  demo-svc = {
    team        = "platform"
    cost_centre = "platform"
    queue       = true
  }

  other-svc = {
    team        = "platform"
    cost_centre = "platform"
    queue       = true
  }
}
