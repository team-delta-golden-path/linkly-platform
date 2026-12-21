locals {
  lifecycle_policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep the newest ${var.tagged_images_to_keep} tagged images. Untagged signatures, attestations and index manifests are never matched."
        selection = {
          tagStatus      = "tagged"
          tagPatternList = ["*"]
          countType      = "imageCountMoreThan"
          countNumber    = var.tagged_images_to_keep
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}