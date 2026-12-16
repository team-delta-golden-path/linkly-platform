# Latest Amazon Linux 2023 for Graviton (arm64), to match the t4g instance types
data "aws_ssm_parameter" "al2023_arm64" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

# Created by hand and only looked up here, so the key value never lands in state
data "aws_secretsmanager_secret" "auth_key" {
  name = var.auth_key_secret_name
}

data "aws_region" "current" {}

data "aws_iam_policy_document" "trust" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "read_auth_key" {
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [data.aws_secretsmanager_secret.auth_key.arn]
  }
}