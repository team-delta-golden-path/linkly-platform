locals {
  services_path = "${path.module}/../../services/${var.environment}"

  resource_catalogue = jsondecode(
    file("${path.module}/../../catalogue/resources.json")
  )

  service_files = fileset(local.services_path, "*.json")

  services = {
    for filename in local.service_files :
    trimsuffix(filename, ".json") => jsondecode(
      file("${local.services_path}/${filename}")
    )
  }

  queue_services = {
    for name, config in local.services :
    name => config
    if contains(keys(config.resources), "queue")
  }

  service_tags = {
    for name, config in local.services :
    name => {
      Team        = config.team
      Service     = config.service
      CostCentre  = config.costCentre
      Environment = var.environment
    }
  }
}