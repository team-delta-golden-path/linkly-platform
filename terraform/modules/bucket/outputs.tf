output "bucket_name" {
  description = "Name of the bucket."
  value       = aws_s3_bucket.this.id
}

output "bucket_arn" {
  description = "ARN of the bucket."
  value       = aws_s3_bucket.this.arn
}

output "policy_json" {
  description = "IAM policy that gives a service access to this bucket only. The service role attaches it."
  value       = data.aws_iam_policy_document.access.json
}
