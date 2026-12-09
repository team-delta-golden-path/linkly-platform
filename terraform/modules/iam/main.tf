data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

# EKS Cluster Role

resource "aws_iam_role" "eks_cluster" {
  count = var.create_shared_roles ? 1 : 0
  name  = var.cluster_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "sts:AssumeRole",
          "sts:TagSession"
        ]
        Effect = "Allow"
        Sid    = ""
        Principal = {
          Service = "eks.amazonaws.com"
        }
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "eks_cluster_policy" {
  count      = var.create_shared_roles ? 1 : 0
  role       = aws_iam_role.eks_cluster[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}

resource "aws_iam_role_policy_attachment" "eks_compute_policy" {
  count      = var.create_shared_roles ? 1 : 0
  role       = aws_iam_role.eks_cluster[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSComputePolicy"
}

resource "aws_iam_role_policy_attachment" "eks_block_storage_policy" {
  count      = var.create_shared_roles ? 1 : 0
  role       = aws_iam_role.eks_cluster[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSBlockStoragePolicy"
}

resource "aws_iam_role_policy_attachment" "eks_load_balancing_policy" {
  count      = var.create_shared_roles ? 1 : 0
  role       = aws_iam_role.eks_cluster[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSLoadBalancingPolicy"
}

resource "aws_iam_role_policy_attachment" "eks_networking_policy" {
  count      = var.create_shared_roles ? 1 : 0
  role       = aws_iam_role.eks_cluster[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSNetworkingPolicy"
}

# EKS Node Role

resource "aws_iam_role" "eks_node" {
  name = "${var.eks_node_role_name}-${var.environment}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Sid    = ""
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "eks_worker_node" {
  role       = aws_iam_role.eks_node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodeMinimalPolicy"
}

resource "aws_iam_role_policy_attachment" "ecr_pull" {
  role       = aws_iam_role.eks_node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPullOnly"
}

# ESO

# resource "aws_iam_role" "eso" {
#   name = "${var.eso_role_name}-${var.environment}"

#   assume_role_policy = jsonencode({
#     Version = "2012-10-17"

#     Statement = [{
#       Effect = "Allow"

#       Principal = {
#         Service = "pods.eks.amazonaws.com"
#       }

#       Action = [
#         "sts:AssumeRole",
#         "sts:TagSession"
#       ]
#     }]
#   })
# }

# resource "aws_iam_policy" "eso" {
#   name = "${var.eso_role_name}-${var.environment}-policy"

#   policy = jsonencode({
#     Version = "2012-10-17"

#     Statement = [
#       {
#         Sid    = "ReadSecretsManager"
#         Effect = "Allow"

#         Action = [
#           "secretsmanager:GetSecretValue",
#           "secretsmanager:DescribeSecret"
#         ]

#         Resource = [
#           "setup secrets manager then fill this in"
#         ]
#       }
#     ]
#   })
# }

# resource "aws_iam_role_policy_attachment" "eso" {
#   role       = aws_iam_role.eso.name
#   policy_arn = aws_iam_policy.eso.arn
# }

# # cert-manager Role

# resource "aws_iam_role" "cert_manager" {
#   count = var.create_shared_roles ? 1 : 0
#   name  = var.cert_manager_role_name

#   assume_role_policy = jsonencode({
#     Version = "2012-10-17"

#     Statement = [{
#       Effect = "Allow"

#       Principal = {
#         Service = "pods.eks.amazonaws.com"
#       }

#       Action = [
#         "sts:AssumeRole",
#         "sts:TagSession"
#       ]
#     }]
#   })
# }

# resource "aws_iam_policy" "cert_manager" {
#   count = var.create_shared_roles ? 1 : 0
#   name  = "${var.cert_manager_role_name}-policy"

#   policy = jsonencode({
#     Version = "2012-10-17"

#     Statement = [
#       {
#         Effect = "Allow"

#         Action = [
#           "route53:ChangeResourceRecordSets"
#         ]

#         Resource = [
#           "set up route53 then add this"
#         ]
#       },
#       {
#         Effect = "Allow"

#         Action = [
#           "route53:GetChange"
#         ]

#         Resource = ["arn:aws:route53:::change/*"]
#       },
#       {
#         Effect = "Allow"

#         Action = [
#           "route53:ListHostedZonesByName"
#         ]

#         Resource = ["*"]
#       }
#     ]
#   })
# }

# resource "aws_iam_role_policy_attachment" "cert_manager" {
#   count      = var.create_shared_roles ? 1 : 0
#   role       = aws_iam_role.cert_manager[0].name
#   policy_arn = aws_iam_policy.cert_manager[0].arn
# }

# Fluent Bit IAM Role and Policy: need cloudwatch pr to merge to use log group arn outputs
