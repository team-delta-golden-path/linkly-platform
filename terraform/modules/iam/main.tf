resource "aws_iam_role" "eks_cluster" {
  name               = var.cluster_role_name
  assume_role_policy = data.aws_iam_policy_document.eks_cluster_trust.json

  tags = var.iam_tags
}

resource "aws_iam_role_policy_attachment" "eks_cluster" {
  for_each = local.cluster_policy_arns

  role       = aws_iam_role.eks_cluster.name
  policy_arn = each.value
}

resource "aws_iam_role" "eks_node" {
  name               = var.eks_node_role_name
  assume_role_policy = data.aws_iam_policy_document.eks_node_trust.json

  tags = var.iam_tags
}

resource "aws_iam_role_policy_attachment" "eks_node" {
  for_each = local.node_policy_arns

  role       = aws_iam_role.eks_node.name
  policy_arn = each.value
}