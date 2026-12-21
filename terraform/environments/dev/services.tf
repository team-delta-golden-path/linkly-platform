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