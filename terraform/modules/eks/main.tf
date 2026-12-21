# EKS 1.28+ provides default envelope encryption for all Kubernetes API data using an AWS-owned KMS key.
#trivy:ignore:AWS-0039
#trivy:ignore:AWS-0040 Public on purpose so GitHub-hosted runners can reach the API (TEAMDELTA-88). Access still needs AWS sign-in and an EKS access entry.
#trivy:ignore:AWS-0041 GitHub-hosted runner addresses change too often to list, so any address is allowed (TEAMDELTA-88).
resource "aws_eks_cluster" "main" {
  name     = var.cluster_name
  role_arn = var.cluster_role_arn
  version  = var.cluster_version

  bootstrap_self_managed_addons = false

  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = false
  }

  vpc_config {
    subnet_ids              = var.private_subnet_ids
    endpoint_private_access = true
    endpoint_public_access  = var.endpoint_public_access
    public_access_cidrs     = var.public_access_cidrs
  }

  compute_config {
    enabled       = true
    node_pools    = var.node_pools
    node_role_arn = var.node_role_arn
  }

  kubernetes_network_config {
    elastic_load_balancing {
      enabled = true
    }
  }

  storage_config {
    block_storage {
      enabled = true
    }
  }

  upgrade_policy {
    support_type = "STANDARD"
  }

  enabled_cluster_log_types = var.enabled_cluster_log_types

  tags = var.eks_tags

  depends_on = [aws_cloudwatch_log_group.eks]
}

resource "aws_eks_access_entry" "main" {
  for_each = var.access_entries

  cluster_name  = aws_eks_cluster.main.name
  principal_arn = each.value.principal_arn
  type          = "STANDARD"

  tags = var.eks_tags
}

resource "aws_eks_access_policy_association" "main" {
  for_each = var.access_entries

  cluster_name  = aws_eks_cluster.main.name
  principal_arn = aws_eks_access_entry.main[each.key].principal_arn
  policy_arn    = each.value.policy_arn

  access_scope {
    type       = each.value.access_scope
    namespaces = each.value.namespaces
  }
}

resource "aws_cloudwatch_log_group" "eks" {
  name              = "/aws/eks/${var.cluster_name}/cluster"
  retention_in_days = var.log_retention_in_days

  tags = var.eks_tags
}

resource "aws_eks_pod_identity_association" "addons" {
  for_each = local.pod_identities

  cluster_name    = aws_eks_cluster.main.name
  namespace       = each.value.namespace
  service_account = each.value.service_account
  role_arn        = var.addon_role_arns[try(each.value.role, each.key)]

  tags = var.eks_tags
}
