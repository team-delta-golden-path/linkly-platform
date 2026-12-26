resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1", "1c58a3a8518e8759bf075b76b750d4f2df264fcd"]
  tags            = var.tags
}

resource "aws_iam_policy" "boundary" {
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
        Sid      = "TerraformStateBucketAccess"
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = var.state_bucket_arns
      },
      {
        Sid      = "TerraformStateObjectAccess"
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject"]
        Resource = local.state_object_arns
      },
      {
        Sid      = "TerraformStateLockAccess"
        Effect   = "Allow"
        Action   = ["s3:DeleteObject"]
        Resource = local.state_lock_arns
      },
      {
        Sid      = "ServiceBuckets"
        Effect   = "Allow"
        Action   = ["s3:*"]
        Resource = local.service_bucket_arns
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
        Sid    = "DenyChangingPipelineRoles"
        Effect = "Deny"
        Action = [
          "iam:UpdateAssumeRolePolicy",
          "iam:PutRolePolicy",
          "iam:DeleteRolePolicy",
          "iam:AttachRolePolicy",
          "iam:DetachRolePolicy",
          "iam:DeleteRole"
        ]
        Resource = local.protected_role_arns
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
        Sid      = "TerraformStateBucketAccess"
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = var.state_bucket_arns
      },
      {
        Sid      = "TerraformStateObjectAccess"
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject"]
        Resource = local.state_object_arns
      },
      {
        Sid      = "TerraformStateLockAccess"
        Effect   = "Allow"
        Action   = ["s3:DeleteObject"]
        Resource = local.state_lock_arns
      },
      {
        Sid      = "ServiceBuckets"
        Effect   = "Allow"
        Action   = ["s3:*"]
        Resource = local.service_bucket_arns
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
  name                 = "${var.role_name}-plan"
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
        Resource = local.state_lock_arns
      }
    ]
  })
}

######### read-only role for the check-running workflow

resource "aws_iam_role" "check_running" {
  name                 = "linkly-check-running"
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

resource "aws_iam_role_policy_attachment" "check_running_read_only" {
  role       = aws_iam_role.check_running.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}
