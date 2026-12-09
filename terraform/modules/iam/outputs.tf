output "cluster_role_arn" {
  value = var.create_shared_roles ? aws_iam_role.eks_cluster[0].arn : null
}

output "eks_node_role_arn" {
  value = aws_iam_role.eks_node.arn
}

output "eks_node_role_name" {
  value = aws_iam_role.eks_node.name
}

# output "eso_role_arn" {
#   value = aws_iam_role.eso.arn
# }

# output "cert_manager_role_arn" {
#   value = var.create_shared_roles ? aws_iam_role.cert_manager[0].arn : null
# }