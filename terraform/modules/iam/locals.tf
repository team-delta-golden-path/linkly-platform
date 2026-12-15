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

  cluster_role_name = "linkly-${var.environment}-eks-cluster-role"
  node_role_name    = "linkly-${var.environment}-eks-node-role"

  # One Pod Identity role per add-on, built from these policies in main.tf
  addon_policies = {
    cert-manager     = data.aws_iam_policy_document.cert_manager_dns.json
    external-secrets = data.aws_iam_policy_document.external_secrets.json
    fluent-bit       = data.aws_iam_policy_document.fluent_bit.json
    kyverno          = data.aws_iam_policy_document.kyverno.json
    external-dns     = data.aws_iam_policy_document.external_dns.json
  }
}