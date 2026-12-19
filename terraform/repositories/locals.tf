locals {
  services_path = "${path.module}/../services/dev"

  service_files = fileset(local.services_path, "*.json")

  services = {
    for filename in local.service_files :
    trimsuffix(filename, ".json") => jsondecode(
      file("${local.services_path}/${filename}")
    )
  }

  repositories = {
    for name, repository in module.github_repository :
    name => {
      name = repository.repository_name
      url  = repository.repository_url
      id   = repository.repository_id
    }
  }
}