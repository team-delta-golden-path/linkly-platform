locals {
  bucket_name       = "linkly-${var.service}-${var.environment}-${data.aws_caller_identity.current.account_id}"
  versioning_status = var.type == "versioned" ? "Enabled" : "Suspended"
}
