locals {
  entrypoints = {
    web       = { listener_port = 80, target_port = 8000 }
    websecure = { listener_port = 443, target_port = 8443 }
  }

  cluster_tag = var.cluster_name == null ? {} : { "eks:eks-cluster-name" = var.cluster_name }

  target_group_arns = {
    for name, tg in aws_lb_target_group.traefik : name => tg.arn
  }
}