locals {
  cluster_policy_arns = toset([
    "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy",
    "arn:aws:iam::aws:policy/AmazonEKSComputePolicy",
    "arn:aws:iam::aws:policy/AmazonEKSBlockStoragePolicy",
    "arn:aws:iam::aws:policy/AmazonEKSLoadBalancingPolicy",
    "arn:aws:iam::aws:policy/AmazonEKSNetworkingPolicy"
  ])

  node_policy_arns = toset([
    "arn:aws:iam::aws:policy/AmazonEKSWorkerNodeMinimalPolicy",
    "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPullOnly"
  ])

  cluster_role_name        = "linkly-${var.environment}-eks-cluster-role"
  node_role_name           = "linkly-${var.environment}-eks-node-role"
  cert_manager_role_name   = "linkly-${var.environment}-cert-manager-role"
  cert_manager_policy_name = "linkly-${var.environment}-cert-manager-route53-policy"
}