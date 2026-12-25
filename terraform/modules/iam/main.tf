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

resource "aws_iam_role_policy" "eks_cluster_volume_tags" {
  name   = "volume-tags"
  role   = aws_iam_role.eks_cluster.id
  policy = data.aws_iam_policy_document.eks_cluster_volume_tags.json
}

resource "aws_iam_role_policy" "eks_cluster_node_tags" {
  name   = "node-tags"
  role   = aws_iam_role.eks_cluster.id
  policy = data.aws_iam_policy_document.eks_cluster_node_tags.json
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

resource "aws_iam_role" "addon" {
  for_each = local.addon_policies

  name                 = "linkly-${var.environment}-${each.key}-role"
  assume_role_policy   = data.aws_iam_policy_document.pod_identity_trust.json
  permissions_boundary = var.permissions_boundary_arn

  tags = var.iam_tags
}

resource "aws_iam_policy" "addon" {
  for_each = local.addon_policies

  name   = "linkly-${var.environment}-${each.key}-policy"
  policy = each.value

  tags = var.iam_tags
}

resource "aws_iam_role_policy_attachment" "addon" {
  for_each = local.addon_policies

  role       = aws_iam_role.addon[each.key].name
  policy_arn = aws_iam_policy.addon[each.key].arn
}