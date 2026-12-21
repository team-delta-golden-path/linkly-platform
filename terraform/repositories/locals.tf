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

  account_id    = data.aws_caller_identity.current.account_id
  github_org_id = "362832112"

  oidc_provider_arn = "arn:aws:iam::${local.account_id}:oidc-provider/token.actions.githubusercontent.com"

  permissions_boundary_arn = "arn:aws:iam::${local.account_id}:policy/pipeline-permissions-boundary"

  publishing_roles = {
    for name, config in local.services :
    name => {
      role_name = "linkly-ecr-push-${name}"

      github_repos = {
        (name) = tostring(local.repositories[name].id)
      }

      repository_names = toset([name])

      tags = {
        Team       = config.team
        Service    = name
        CostCentre = config.costCentre
        Component  = "identity"
      }
    }
  }
}

