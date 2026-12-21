locals {
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "pods.eks.amazonaws.com"
        }
        Action = ["sts:AssumeRole", "sts:TagSession"]
      }
    ]
  })

  resource_policies = {
    for name, statements in var.resource_policies :
    name => jsonencode({
      Version   = "2012-10-17"
      Statement = statements
    })
  }
}