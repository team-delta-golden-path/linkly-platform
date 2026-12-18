module "service_identity" {
  source = "../../modules/service-identity"

  for_each = local.queue_services

  service                  = each.value.service
  environment              = var.environment
  cluster_name             = module.eks.cluster_name
  permissions_boundary_arn = var.permissions_boundary_arn
  tags                     = local.service_tags[each.key]

  depends_on = [terraform_data.service_validation]
}