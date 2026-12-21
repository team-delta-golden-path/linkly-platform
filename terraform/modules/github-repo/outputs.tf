output "repository_name" {
  description = "Name of the provisioned repository"
  value       = github_repository.this.name
}

output "repository_url" {
  description = "URL of the provisioned repository"
  value       = github_repository.this.html_url
}

output "repository_id" {
  description = "ID of the provisioned repository"
  value       = github_repository.this.repo_id
}