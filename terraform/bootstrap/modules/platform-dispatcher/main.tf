resource "aws_cloudwatch_log_group" "dispatcher" {
  name              = "/aws/lambda/${var.function_name}"
  retention_in_days = var.log_retention_days

  tags = var.tags
}

resource "aws_iam_role" "dispatcher" {
  name                 = var.function_name
  assume_role_policy   = local.assume_role_policy
  permissions_boundary = var.permissions_boundary_arn

  tags = var.tags
}

resource "aws_iam_role_policy" "dispatcher" {
  name   = "${var.function_name}-execution"
  role   = aws_iam_role.dispatcher.id
  policy = local.execution_policy
}

resource "aws_lambda_function" "dispatcher" {
  function_name = var.function_name
  role          = aws_iam_role.dispatcher.arn

  runtime       = "python3.12"
  handler       = "handler.handler"
  architectures = ["x86_64"]

  filename         = data.archive_file.dispatcher.output_path
  source_code_hash = data.archive_file.dispatcher.output_base64sha256

  timeout     = 30
  memory_size = 128

  environment {
    variables = local.environment_variables
  }

  depends_on = [
    aws_iam_role_policy.dispatcher,
    aws_cloudwatch_log_group.dispatcher
  ]

  tags = var.tags
}

resource "aws_cloudwatch_event_rule" "dispatcher" {
  name          = var.function_name
  description   = "Trigger platform reconciliation after successful ECR image publication"
  event_pattern = local.event_pattern

  tags = var.tags
}

resource "aws_cloudwatch_event_target" "dispatcher" {
  rule      = aws_cloudwatch_event_rule.dispatcher.name
  target_id = var.function_name
  arn       = aws_lambda_function.dispatcher.arn

  retry_policy {
    maximum_event_age_in_seconds = 3600
    maximum_retry_attempts       = 10
  }
}

resource "aws_lambda_permission" "eventbridge" {
  statement_id  = "AllowEventBridgeInvocation"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.dispatcher.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.dispatcher.arn
}