output "repository_url" {
  description = "ECR repository URL for each repository, keyed by name."
  value       = { for name, repo in aws_ecr_aws_ecr_repository.services : name => repo.repository_url }
}