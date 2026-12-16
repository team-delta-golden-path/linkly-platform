output "cluster_role_arn" {
  description = "ARN of the EKS cluster IAM role"
  value       = aws_iam_role.eks_cluster.arn
}

output "node_role_arn" {
  description = "ARN of the EKS node IAM role"
  value       = aws_iam_role.eks_node.arn
}

output "node_role_name" {
  description = "Name of the EKS node IAM role, for the Auto Mode NodeClass"
  value       = aws_iam_role.eks_node.name
}

output "addon_role_arns" {
  description = "Add-on IAM role ARNs by name (cert-manager, external-secrets, fluent-bit, kyverno), for their EKS Pod Identity associations"
  value       = { for name, role in aws_iam_role.addon : name => role.arn }
}