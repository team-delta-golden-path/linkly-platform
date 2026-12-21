output "function_arn" {
  value = aws_lambda_function.dispatcher.arn
}

output "function_name" {
  value = aws_lambda_function.dispatcher.function_name
}

output "event_rule_arn" {
  value = aws_cloudwatch_event_rule.dispatcher.arn
}