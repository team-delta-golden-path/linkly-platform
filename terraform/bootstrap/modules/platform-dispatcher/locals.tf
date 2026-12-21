locals {
  package_directory = "${path.module}/build"
  package_path      = "${path.module}/dispatcher.zip"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  execution_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ReadDispatcherCredentials"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = data.aws_secretsmanager_secret.dispatcher.arn
      },
      {
        Sid    = "WriteFunctionLogs"
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "${aws_cloudwatch_log_group.dispatcher.arn}:*"
      }
    ]
  })

  event_pattern = jsonencode({
    source        = ["aws.ecr"]
    "detail-type" = ["ECR Image Action"]

    detail = {
      "action-type" = ["PUSH"]
      result        = ["SUCCESS"]
    }
  })

  environment_variables = {
    SECRET_ARN          = data.aws_secretsmanager_secret.dispatcher.arn
    GITHUB_ORGANISATION = var.github_organisation
    GITHUB_REPOSITORY   = var.github_repository
  }
}