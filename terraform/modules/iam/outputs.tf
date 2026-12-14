output "cluster_role_arn" {
  description = "ARN of the EKS cluster IAM role"
  value       = aws_iam_role.eks_cluster.arn
}

output "node_role_arn" {
  description = "ARN of the EKS node IAM role"
  value       = aws_iam_role.eks_node.arn
}

output "cert_manager_role_arn" {
  description = "ARN of the cert-manager IAM role, for its EKS Pod Identity association"
  value       = aws_iam_role.cert_manager.arn
}