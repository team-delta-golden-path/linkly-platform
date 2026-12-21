resource "aws_lb" "this" {
  name = "${var.environment}-nlb"
  # trivy:ignore:AWS-0053 Public by design: internet-facing entry point to Traefik (Gateway API). Exposure limited by the NLB security group (80/443 only).
  internal           = false
  load_balancer_type = "network"
  subnets            = var.public_subnet_ids
  security_groups    = [var.nlb_security_group_id]

  enable_cross_zone_load_balancing = true
  enable_deletion_protection       = false

  tags = var.nlb_tags
}

resource "aws_lb_target_group" "traefik" {
  for_each = local.entrypoints

  name        = "${var.environment}-traefik-${each.key}"
  port        = each.value.target_port
  protocol    = each.value.protocol
  target_type = "ip"
  vpc_id      = var.vpc_id

  tags = merge(var.nlb_tags, {
    "eks:eks-cluster-name" = var.cluster_name
  })
}

resource "aws_lb_listener" "traefik" {
  for_each = local.entrypoints

  load_balancer_arn = aws_lb.this.arn
  port              = each.value.listener_port
  protocol          = each.value.protocol
  certificate_arn   = each.value.certificate_arn
  ssl_policy        = each.value.ssl_policy

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.traefik[each.key].arn
  }

  tags = var.nlb_tags
}