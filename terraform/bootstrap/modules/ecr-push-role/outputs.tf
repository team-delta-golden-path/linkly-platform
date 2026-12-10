output "role_arn" {
  description = "ARN of the ECR push role."
  value       = aws_iam_role.ecr_push.arn
}
