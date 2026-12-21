output "function_arn" {
  description = "ARN of the platform dispatcher Lambda function."
  value       = aws_lambda_function.dispatcher.arn
}

output "function_name" {
  description = "Name of the platform dispatcher Lambda function."
  value       = aws_lambda_function.dispatcher.function_name
}

output "event_rule_arn" {
  description = "ARN of the EventBridge rule triggering image reconciliation."
  value       = aws_cloudwatch_event_rule.dispatcher.arn
}