resource "aws_iam_role" "this" {
  name                 = "${local.name}-role"
  assume_role_policy   = data.aws_iam_policy_document.trust.json
  permissions_boundary = var.permissions_boundary_arn

  tags = var.tags
}

resource "aws_iam_role_policy" "read_auth_key" {
  name   = "read-tailscale-auth-key"
  role   = aws_iam_role.this.id
  policy = data.aws_iam_policy_document.read_auth_key.json
}

resource "aws_iam_instance_profile" "this" {
  name = local.name
  role = aws_iam_role.this.name

  tags = var.tags
}

resource "aws_security_group" "this" {
  name_prefix = "${local.name}-"
  description = "Tailscale subnet router. Outbound only, nothing connects in"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, {
    Name = local.name
  })

  lifecycle {
    create_before_destroy = true
  }
}

#trivy:ignore:AWS-0104 Tailscale's coordination server, DERP relays and package repo are public with changing addresses
resource "aws_vpc_security_group_egress_rule" "https" {
  description       = "Tailscale control plane, DERP relays, packages, Secrets Manager and the EKS API"
  security_group_id = aws_security_group.this.id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"

  tags = var.tags
}

#trivy:ignore:AWS-0104 WireGuard NAT traversal uses random UDP ports on laptops and runners
resource "aws_vpc_security_group_egress_rule" "udp" {
  description       = "WireGuard, STUN and DNS"
  security_group_id = aws_security_group.this.id
  ip_protocol       = "udp"
  from_port         = 0
  to_port           = 65535
  cidr_ipv4         = "0.0.0.0/0"

  tags = var.tags
}

resource "aws_vpc_security_group_ingress_rule" "cluster_from_router" {
  description                  = "EKS API from the Tailscale subnet router"
  security_group_id            = var.cluster_security_group_id
  referenced_security_group_id = aws_security_group.this.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443

  tags = var.tags
}

resource "aws_instance" "this" {
  ami                         = data.aws_ssm_parameter.al2023_arm64.insecure_value
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [aws_security_group.this.id]
  iam_instance_profile        = aws_iam_instance_profile.this.name
  associate_public_ip_address = false
  user_data_replace_on_change = true

  user_data = templatefile("${path.module}/user-data.sh.tftpl", {
    region     = data.aws_region.current.region
    secret_arn = data.aws_secretsmanager_secret.auth_key.arn
    hostname   = local.name
    vpc_cidr   = var.vpc_cidr
  })

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type = "gp3"
    encrypted   = true
  }

  tags = merge(var.tags, {
    Name = local.name
  })

  lifecycle {
    # AWS updates the "latest AL2023" SSM parameter whenever it publishes a new AMI.
    # Ignoring it stops the router being replaced mid-session. A teardown and rebuild still gets the newest AMI.
    ignore_changes = [ami]
  }
}