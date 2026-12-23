# Latest Amazon Linux 2023 for Graviton (arm64), to match the t4g instance types
data "aws_ssm_parameter" "al2023_arm64" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

# Created by hand and only looked up here, so the client secret never lands in state
data "aws_secretsmanager_secret" "oauth_client" {
  name = var.oauth_secret_name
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

data "aws_iam_policy_document" "read_oauth_secret" {
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [data.aws_secretsmanager_secret.oauth_client.arn]
  }
}
