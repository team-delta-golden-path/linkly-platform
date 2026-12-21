locals {
  entrypoints = {
    web = {
      listener_port   = 80
      target_port     = 8000
      protocol        = "TCP"
      certificate_arn = null
      ssl_policy      = null
    }

    websecure = {
      listener_port   = 443
      target_port     = 8443
      protocol        = "TLS"
      certificate_arn = var.certificate_arn
      ssl_policy      = "ELBSecurityPolicy-TLS13-1-2-2021-06"
    }
  }

  target_group_arns = {
    for name, tg in aws_lb_target_group.traefik : name => tg.arn
  }
}