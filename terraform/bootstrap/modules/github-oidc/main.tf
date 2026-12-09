data "aws_caller_identity" "current" {}

locals {
  account_id          = data.aws_caller_identity.current.account_id
  boundary_arn        = "arn:aws:iam::${local.account_id}:policy/${var.boundary_name}"
  apply_subs          = [for repo, id in var.github_repos : "repo:${var.github_org}@${var.github_org_id}/${repo}@${id}:ref:refs/heads/main"]
  plan_subs           = [for repo, id in var.github_repos : "repo:${var.github_org}@${var.github_org_id}/${repo}@${id}:pull_request"]
  role_arn            = "arn:aws:iam::${local.account_id}:role/${var.role_name}"
  pipeline_policy_arn = "arn:aws:iam::${local.account_id}:policy/${var.role_name}-permissions"
}

resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1", "1c58a3a8518e8759bf075b76b750d4f2df264fcd"]
  tags            = var.tags
}

resource "aws_iam_policy" "boundary" {
  # checkov:skip=CKV_AWS_286:Boundary for the Terraform apply role, deny statements block escalation
  # checkov:skip=CKV_AWS_287:Boundary for the Terraform apply role, IAM users and access keys are denied
  # checkov:skip=CKV_AWS_288:Terraform apply role needs to manage S3, secrets and SSM
  # checkov:skip=CKV_AWS_289:Terraform apply role needs to manage IAM and KMS policies
  # checkov:skip=CKV_AWS_290:Terraform apply role needs write access to build infrastructure
  # checkov:skip=CKV_AWS_355:Resources are created by Terraform so ARNs are not known ahead of time

  name = var.boundary_name
  tags = var.tags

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
        Sid      = "AllowIam"
        Effect   = "Allow"
        Action   = ["iam:*"]
        Resource = "*"
      },
      {
        Sid      = "DenyRolesWithoutBoundary"
        Effect   = "Deny"
        Action   = ["iam:CreateRole", "iam:PutRolePermissionsBoundary"]
        Resource = "*"
        Condition = {
          StringNotEquals = {
            "iam:PermissionsBoundary" = local.boundary_arn
          }
        }
      },
      {
        Sid      = "DenyRemovingBoundary"
        Effect   = "Deny"
        Action   = ["iam:DeleteRolePermissionsBoundary"]
        Resource = "*"
      },
      {
        Sid    = "DenyChangingBoundary"
        Effect = "Deny"
        Action = [
          "iam:CreatePolicyVersion",
          "iam:DeletePolicy",
          "iam:SetDefaultPolicyVersion"
        ]
        Resource = local.boundary_arn
      },
      {
        Sid      = "DenyIamUsersAndKeys"
        Effect   = "Deny"
        Action   = ["iam:*User*", "iam:*AccessKey*", "iam:*LoginProfile*"]
        Resource = "*"
      },
      {
        Sid    = "DenyChangingOwnRole"
        Effect = "Deny"
        Action = [
          "iam:UpdateAssumeRolePolicy",
          "iam:PutRolePolicy",
          "iam:DeleteRolePolicy",
          "iam:AttachRolePolicy",
          "iam:DetachRolePolicy",
          "iam:DeleteRole"
        ]
        Resource = local.role_arn
      },
      {
        Sid    = "DenyChangingOwnPermissions"
        Effect = "Deny"
        Action = [
          "iam:CreatePolicyVersion",
          "iam:DeletePolicyVersion",
          "iam:SetDefaultPolicyVersion",
          "iam:DeletePolicy"
        ]
        Resource = local.pipeline_policy_arn
      }
    ]
  })
}

resource "aws_iam_role" "pipeline" {
  name                 = var.role_name
  permissions_boundary = aws_iam_policy.boundary.arn
  tags                 = var.tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.github.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }
          StringLike = {
            "token.actions.githubusercontent.com:sub" = local.apply_subs
          }
        }
      }
    ]
  })
}

resource "aws_iam_policy" "pipeline" {
  # checkov:skip=CKV_AWS_287:Terraform apply role needs to read and manage secrets, IAM users and access keys are denied by the boundary
  # checkov:skip=CKV_AWS_286:Terraform apply role, limited by the permissions boundary and main-only trust
  # checkov:skip=CKV_AWS_288:Terraform apply role needs to manage S3, secrets and SSM
  # checkov:skip=CKV_AWS_289:Terraform apply role needs to manage IAM and KMS policies
  # checkov:skip=CKV_AWS_290:Terraform apply role needs write access to build infrastructure
  # checkov:skip=CKV_AWS_355:Resources are created by Terraform so ARNs are not known ahead of time

  name = "${var.role_name}-permissions"
  tags = var.tags

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = var.allowed_services
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = var.iam_actions
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "pipeline" {
  role       = aws_iam_role.pipeline.name
  policy_arn = aws_iam_policy.pipeline.arn
}

######### read-only plan role

resource "aws_iam_role" "plan" {
  name = "${var.role_name}-plan"
  tags = var.tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.github.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }
          StringLike = {
            "token.actions.githubusercontent.com:sub" = local.plan_subs
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "plan_read_only" {
  role       = aws_iam_role.plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

resource "aws_iam_role_policy" "plan_state_lock" {
  name = "${var.role_name}-plan-state-lock"
  role = aws_iam_role.plan.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "TerraformStateLock"
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:DeleteObject"]
        Resource = "arn:aws:s3:::linkly-*-tfstate/*.tflock"
      }
    ]
  })
}