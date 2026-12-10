module "cloudwatch" {
  source = "../../modules/cloudwatch"

  log_groups = var.cloudwatch_log_groups
  cloudwatch_tags       = var.cloudwatch_tags
}