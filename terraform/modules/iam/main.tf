resource "aws_iam_role" "eks_cluster" {
  name                 = local.cluster_role_name
  assume_role_policy   = data.aws_iam_policy_document.eks_cluster_trust.json
  permissions_boundary = var.permissions_boundary_arn

  tags = var.iam_tags
}

resource "aws_iam_role_policy_attachment" "eks_cluster" {
  for_each = local.cluster_policy_arns

  role       = aws_iam_role.eks_cluster.name
  policy_arn = each.value
}

resource "aws_iam_role" "eks_node" {
  name                 = local.node_role_name
  assume_role_policy   = data.aws_iam_policy_document.eks_node_trust.json
  permissions_boundary = var.permissions_boundary_arn

  tags = var.iam_tags
}

resource "aws_iam_role_policy_attachment" "eks_node" {
  for_each = local.node_policy_arns

  role       = aws_iam_role.eks_node.name
  policy_arn = each.value
}

resource "aws_iam_role" "cert_manager" {
  name                 = local.cert_manager_role_name
  assume_role_policy   = data.aws_iam_policy_document.cert_manager_trust.json
  permissions_boundary = var.permissions_boundary_arn

  tags = var.iam_tags
}

resource "aws_iam_policy" "cert_manager" {
  name   = local.cert_manager_policy_name
  policy = data.aws_iam_policy_document.cert_manager_dns.json

  tags = var.iam_tags
}

resource "aws_iam_role_policy_attachment" "cert_manager" {
  role       = aws_iam_role.cert_manager.name
  policy_arn = aws_iam_policy.cert_manager.arn
}