data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
}

resource "aws_iam_group" "engineers" {
  name = var.group_name
}

resource "aws_iam_policy" "engineers" {
  name        = "linkly-platform-engineers"
  description = "AWS services the platform engineers use, and no access keys."
  tags        = var.tags

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AllowPlatformServices"
        Effect   = "Allow"
        Action   = var.allowed_services
        Resource = "*"
      },
      {
        Sid      = "DenyAccessKeys"
        Effect   = "Deny"
        Action   = ["iam:CreateAccessKey"]
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_policy" "terraform_iam_access" {
  name = "LinklyTerraformIAMAccess"
  tags = var.tags

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ReadIAMResources"
        Effect   = "Allow"
        Action   = ["iam:Get*", "iam:List*"]
        Resource = "*"
      },
      {
        Sid      = "CreateBoundedLinklyRoles"
        Effect   = "Allow"
        Action   = "iam:CreateRole"
        Resource = "arn:aws:iam::${local.account_id}:role/linkly-*"
        Condition = {
          StringEquals = {
            "iam:PermissionsBoundary" = "arn:aws:iam::${local.account_id}:policy/pipeline-permissions-boundary"
          }
        }
      },
      {
        Sid    = "ManageLinklyRoles"
        Effect = "Allow"
        Action = [
          "iam:DeleteRole",
          "iam:TagRole",
          "iam:UntagRole",
          "iam:AttachRolePolicy",
          "iam:DetachRolePolicy",
          "iam:PutRolePolicy",
          "iam:DeleteRolePolicy",
          "iam:UpdateRole",
          "iam:UpdateRoleDescription",
          "iam:UpdateAssumeRolePolicy"
        ]
        Resource = "arn:aws:iam::${local.account_id}:role/linkly-*"
        Condition = {
          StringEquals = {
            "iam:PermissionsBoundary" = "arn:aws:iam::${local.account_id}:policy/pipeline-permissions-boundary"
          }
        }
      },
      {
        Sid    = "ManageLinklyPolicies"
        Effect = "Allow"
        Action = [
          "iam:CreatePolicy",
          "iam:DeletePolicy",
          "iam:CreatePolicyVersion",
          "iam:DeletePolicyVersion",
          "iam:SetDefaultPolicyVersion",
          "iam:TagPolicy",
          "iam:UntagPolicy"
        ]
        Resource = "arn:aws:iam::${local.account_id}:policy/linkly-*"
      },
      {
        Sid      = "PassLinklyRoles"
        Effect   = "Allow"
        Action   = "iam:PassRole"
        Resource = "arn:aws:iam::${local.account_id}:role/linkly-*"
        Condition = {
          StringEquals = {
            "iam:PassedToService" = [
              "eks.amazonaws.com",
              "ec2.amazonaws.com",
              "pods.eks.amazonaws.com"
            ]
          }
        }
      },
      {
        Sid    = "UpdateBootstrapPolicies"
        Effect = "Allow"
        Action = [
          "iam:CreatePolicyVersion",
          "iam:DeletePolicyVersion",
          "iam:SetDefaultPolicyVersion"
        ]
        Resource = [
          "arn:aws:iam::${local.account_id}:policy/pipeline-permissions-boundary",
          "arn:aws:iam::${local.account_id}:policy/github-actions-pipeline-permissions"
        ]
      },
      {
        Sid      = "TagLinklyRoles"
        Effect   = "Allow"
        Action   = ["iam:TagRole", "iam:UntagRole"]
        Resource = "arn:aws:iam::${local.account_id}:role/linkly-*"
      }
    ]
  })
}

resource "aws_iam_group_policy_attachments_exclusive" "engineers" {
  group_name = aws_iam_group.engineers.name

  policy_arns = [
    aws_iam_policy.engineers.arn,
    aws_iam_policy.terraform_iam_access.arn,
    "arn:aws:iam::aws:policy/SignInLocalDevelopmentAccess"
  ]
}
