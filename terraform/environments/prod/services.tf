module "queue" {
  source   = "../../modules/queue"
  for_each = local.queue_services

  service     = each.key
  environment = var.environment
  fifo_queue  = each.value.fifo_queue
  tags        = local.service_tags[each.key]

  depends_on = [terraform_data.service_validation]
}

module "service_identity" {
  source   = "../../modules/service-identity"
  for_each = local.identity_services

  service                  = each.key
  environment              = var.environment
  cluster_name             = module.eks.cluster_name
  permissions_boundary_arn = var.permissions_boundary_arn
  resource_policies        = local.service_policies[each.key]
  tags                     = local.service_tags[each.key]

  depends_on = [terraform_data.service_validation]
}

module "bucket" {
  source   = "../../modules/bucket"
  for_each = local.bucket_services

  service       = each.key
  environment   = var.environment
  type          = each.value.type
  force_destroy = true
  tags          = local.service_tags[each.key]

  depends_on = [terraform_data.service_validation]
}

module "dynamodb" {
  source   = "../../modules/dynamodb"
  for_each = local.dynamodb_services

  service                        = each.key
  environment                    = var.environment
  size                           = each.value.size
  point_in_time_recovery_enabled = false
  tags                           = local.service_tags[each.key]

  depends_on = [terraform_data.service_validation]
}

module "postgres" {
  source   = "../../modules/postgres"
  for_each = local.postgres_services

  service                     = each.key
  environment                 = var.environment
  size                        = each.value.size
  vpc_id                      = module.vpc.vpc_id
  private_subnet_ids          = module.vpc.private_subnet_ids
  allowed_security_group_id   = module.vpc.eks_nodes_security_group_id
  deletion_protection_enabled = false
  final_snapshot_enabled      = false
  alarm_topic_arn             = var.database_alerts_topic_arn
  tags                        = local.service_tags[each.key]

  depends_on = [terraform_data.service_validation]
}

# One log group per service, tagged with the team that requested it (ADR-0008).
# The name must match log_group_template in values/fluent-bit.yaml.
module "service_logs" {
  source   = "../../modules/cloudwatch"
  for_each = local.services

  log_groups = {
    "/linkly/${var.environment}/namespaces/${each.key}-${var.environment}" = var.service_log_retention_days
  }
  cloudwatch_tags = local.service_tags[each.key]

  depends_on = [terraform_data.service_validation]
}

module "shared_postgres" {
  source = "../../modules/postgres"

  service                     = "shared"
  environment                 = var.environment
  size                        = "large"
  multi_az                    = true
  vpc_id                      = module.vpc.vpc_id
  private_subnet_ids          = module.vpc.private_subnet_ids
  allowed_security_group_id   = module.vpc.eks_nodes_security_group_id
  deletion_protection_enabled = false
  final_snapshot_enabled      = false
  alarm_topic_arn             = var.database_alerts_topic_arn

  tags = {
    Team       = "platform"
    Service    = "shared-postgres"
    CostCentre = "platform"
  }
}

module "shared_database" {
  source   = "../../modules/shared-database"
  for_each = local.shared_postgres_services

  service     = each.key
  environment = var.environment
  tags        = local.service_tags[each.key]

  depends_on = [terraform_data.service_validation]
}
