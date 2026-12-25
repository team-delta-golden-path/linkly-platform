data "aws_iam_policy_document" "eks_cluster_trust" {
  statement {
    effect = "Allow"

    actions = [
      "sts:AssumeRole",
      "sts:TagSession"
    ]

    principals {
      type        = "Service"
      identifiers = ["eks.amazonaws.com"]
    }
  }
}

# EKS Auto Mode's managed policy refuses our own tags on the disks it creates
data "aws_iam_policy_document" "eks_cluster_volume_tags" {
  statement {
    effect = "Allow"

    actions = ["ec2:CreateVolume"]

    resources = ["arn:aws:ec2:*:*:volume/*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/eks:eks-cluster-name"
      values   = ["&{aws:PrincipalTag/eks:eks-cluster-name}"]
    }
  }
}

data "aws_iam_policy_document" "eks_node_trust" {
  statement {
    effect = "Allow"

    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "pod_identity_trust" {
  statement {
    effect = "Allow"

    actions = [
      "sts:AssumeRole",
      "sts:TagSession"
    ]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "external_secrets" {
  statement {
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = ["arn:aws:secretsmanager:*:*:secret:linkly/${var.environment}/platform/*"]
  }
}

data "aws_iam_policy_document" "fluent_bit" {
  statement {
    effect = "Allow"

    actions = [
      "logs:CreateLogGroup",
      "logs:PutRetentionPolicy",
      "logs:DescribeLogStreams",
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]

    # The trailing * also covers each log group's streams
    resources = ["arn:aws:logs:*:*:log-group:/linkly/${var.environment}/*"]
  }
}

# trivy:ignore:AWS-0057 ecr:GetAuthorizationToken does not support resource-level permissions. Image reads are limited to ECR repositories.
data "aws_iam_policy_document" "kyverno" {
  statement {
    effect    = "Allow"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    effect    = "Allow"
    actions   = ["ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer", "ecr:DescribeImages"]
    resources = ["arn:aws:ecr:*:*:repository/*"]
  }
}

# trivy:ignore:AWS-0057 ListHostedZones does not support resource-level permissions. Record changes are limited to the platform zone.
data "aws_iam_policy_document" "external_dns" {
  statement {
    effect = "Allow"

    actions = [
      "route53:ChangeResourceRecordSets",
      "route53:ListResourceRecordSets",
      "route53:ListTagsForResources"
    ]

    resources = [var.route53_zone_arn]
  }

  statement {
    effect    = "Allow"
    actions   = ["route53:ListHostedZones"]
    resources = ["*"]
  }
}

# The disk tag problem again, this time for servers and their network cards
# trivy:ignore:AWS-0057 The IDs don't exist until creation, so the conditions limit these to this cluster
data "aws_iam_policy_document" "eks_cluster_node_tags" {
  statement {
    effect = "Allow"

    actions = [
      "ec2:CreateFleet",
      "ec2:RunInstances",
      "ec2:CreateLaunchTemplate"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/eks:eks-cluster-name"
      values   = ["&{aws:PrincipalTag/eks:eks-cluster-name}"]
    }

    condition {
      test     = "StringLike"
      variable = "aws:RequestTag/eks:kubernetes-node-class-name"
      values   = ["*"]
    }

    condition {
      test     = "StringLike"
      variable = "aws:RequestTag/eks:kubernetes-node-pool-name"
      values   = ["*"]
    }
  }

  statement {
    effect = "Allow"

    actions = ["ec2:CreateNetworkInterface"]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/eks:eks-cluster-name"
      values   = ["&{aws:PrincipalTag/eks:eks-cluster-name}"]
    }

    condition {
      test     = "StringLike"
      variable = "aws:RequestTag/eks:kubernetes-cni-node-name"
      values   = ["*"]
    }
  }
}
