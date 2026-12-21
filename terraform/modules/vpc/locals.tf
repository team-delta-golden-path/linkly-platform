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

  tailscale_router_name = "linkly-${var.environment}-tailscale-router"

  # TCP ports pods use to reach pods on other nodes. Everything else between nodes is blocked.
  # Pods on the same node never cross the security group, so only cross-node traffic is listed.
  node_to_node_ports = {
    fluent_bit_metrics         = 2020
    grafana                    = 3000
    argocd_redis               = 6379
    external_dns_metrics       = 7979
    kyverno_metrics            = 8000
    services_and_metrics       = 8080
    argocd_repo_server         = 8081
    argocd_controller_metrics  = 8082
    argocd_server_metrics      = 8083
    argocd_repo_server_metrics = 8084
    prometheus                 = 9090
    alertmanager               = 9093
    node_and_traefik_metrics   = 9100
    cert_manager_metrics       = 9402
    kubelet_and_webhooks       = 10250
  }
}

