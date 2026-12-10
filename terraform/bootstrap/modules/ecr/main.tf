resource "aws_ecr_repository" "services" {
  for_each = var.repository_names

  name                 = each.key
  image_tag_mutability = "IMMUTABLE"

  encryption_configuration {
    encryption_type = "AES256"
  }

  lifecycle {
    prevent_destroy = true
  }

  tags = merge(var.tags, { Name = each.key })
}