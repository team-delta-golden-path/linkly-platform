resource "aws_iam_role" "this" {
  name                 = "svc-${var.service}-${var.environment}"
  permissions_boundary = var.permissions_boundary_arn
  assume_role_policy   = local.assume_role_policy

  tags = var.tags
}

resource "aws_iam_role_policy" "this" {
  for_each = var.resource_policies

  name   = "svc-${var.service}-${var.environment}-${each.key}"
  role   = aws_iam_role.this.id
  policy = local.resource_policies[each.key]
}

resource "aws_eks_pod_identity_association" "this" {
  cluster_name    = var.cluster_name
  namespace       = "${var.service}-${var.environment}"
  service_account = var.service
  role_arn        = aws_iam_role.this.arn

  tags = var.tags
}

