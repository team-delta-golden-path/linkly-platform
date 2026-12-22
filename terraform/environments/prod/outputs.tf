# Outputs for this environment go here (Terraform standard module structure).
output "queue_urls" {
  description = "Queue URL for each service that asked for one."
  value       = local.queue_urls
}

output "bucket_names" {
  description = "Bucket name for each service that asked for one."
  value       = { for name, bucket in module.bucket : name => bucket.bucket_name }
}

output "table_names" {
  description = "DynamoDB table name for each service that asked for one."
  value       = { for name, table in module.dynamodb : name => table.table_name }
}

output "postgres_databases" {
  description = "Connection details for each service that asked for a database."
  value = {
    for name, database in module.postgres :
    name => {
      endpoint   = database.db_endpoint
      port       = database.db_port
      name       = database.db_name
      secret_arn = database.secret_arn
    }
  }
}
