resource "aws_iam_role" "this" {
  name                 = "${local.name}-role"
  assume_role_policy   = data.aws_iam_policy_document.trust.json
  permissions_boundary = var.permissions_boundary_arn

  tags = var.tags
}

resource "aws_iam_role_policy" "read_oauth_secret" {
  name   = "read-tailscale-oauth-secret"
  role   = aws_iam_role.this.id
  policy = data.aws_iam_policy_document.read_oauth_secret.json
}

resource "aws_iam_instance_profile" "this" {
  name = local.name
  role = aws_iam_role.this.name

  tags = var.tags
}

resource "aws_instance" "this" {
  ami                         = data.aws_ssm_parameter.al2023_arm64.insecure_value
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [var.security_group_id]
  iam_instance_profile        = aws_iam_instance_profile.this.name
  associate_public_ip_address = false
  user_data_replace_on_change = true

  user_data = templatefile("${path.module}/user-data.sh.tftpl", {
    region     = data.aws_region.current.region
    secret_arn = data.aws_secretsmanager_secret.oauth_client.arn
    hostname   = local.name
    router_tag = "tag:linkly-${var.environment}-router"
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
