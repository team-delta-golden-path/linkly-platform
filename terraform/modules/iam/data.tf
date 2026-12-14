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

data "aws_iam_policy_document" "cert_manager_trust" {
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

# trivy:ignore:AWS-0057 GetChange only works on change/*, and ListHostedZonesByName does not support resource-level permissions. Record changes are limited to the platform zone and _acme-challenge TXT records.
data "aws_iam_policy_document" "cert_manager_dns" {
  statement {
    effect = "Allow"

    actions   = ["route53:GetChange"]
    resources = ["arn:aws:route53:::change/*"]
  }

  statement {
    effect = "Allow"

    actions   = ["route53:ListResourceRecordSets"]
    resources = [var.route53_zone_arn]
  }

  statement {
    effect = "Allow"

    actions   = ["route53:ChangeResourceRecordSets"]
    resources = [var.route53_zone_arn]

    condition {
      test     = "ForAllValues:StringEquals"
      variable = "route53:ChangeResourceRecordSetsRecordTypes"
      values   = ["TXT"]
    }

    condition {
      test     = "ForAllValues:StringLike"
      variable = "route53:ChangeResourceRecordSetsNormalizedRecordNames"
      values   = ["_acme-challenge.*"]
    }
  }

  statement {
    effect = "Allow"

    actions   = ["route53:ListHostedZonesByName"]
    resources = ["*"]
  }
}