# trivy:ignore:AWS-0025 Encrypted with the AWS managed key for DynamoDB at no monthly cost. A customer managed KMS key per table adds $1 a month each; revisit if a service stores regulated data.
resource "aws_dynamodb_table" "this" {
  name         = local.table_name
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "pk"
  range_key    = "sk"

  attribute {
    name = "pk"
    type = "S"
  }

  attribute {
    name = "sk"
    type = "S"
  }

  on_demand_throughput {
    max_read_request_units  = local.max_request_units[var.size]
    max_write_request_units = local.max_request_units[var.size]
  }

  server_side_encryption {
    enabled = true
  }

  point_in_time_recovery {
    enabled = var.point_in_time_recovery_enabled
  }

  tags = var.tags
}
