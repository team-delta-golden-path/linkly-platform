locals {
  # Service discovery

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

  # Platform guardrails

  approved_teams = toset([
    "accounts",
    "analytics",
    "growth",
    "integrations",
    "links",
    "mobile"
  ])

  reserved_service_names = toset([
    "argocd",
    "demo-svc",
    "grafana",
    "other-svc",
    "postgres",
    "rdsadmin",
    "shared",
    "template0",
    "template1"
  ])

  # Configuration validation

  valid_schema_versions = alltrue([
    for name, config in local.services :
    try(config.schemaVersion == 1, false)
  ])

  valid_service_names = alltrue([
    for name, config in local.services :
    try(
      name == config.service &&
      can(regex("^[a-z][a-z0-9-]{2,29}$", name)) &&
      !endswith(name, "-") &&
      !strcontains(name, "--") &&
      !startswith(name, "linkly-") &&
      !contains(local.reserved_service_names, name),
      false
    )
  ])

  valid_environments = alltrue([
    for name, config in local.services :
    try(config.environment == var.environment, false)
  ])

  valid_teams = alltrue([
    for name, config in local.services :
    try(contains(local.approved_teams, config.team), false)
  ])

  valid_cost_centres = alltrue([
    for name, config in local.services :
    try(config.costCentre == config.team, false)
  ])

  valid_resource_types = alltrue([
    for name, config in local.services :
    try(
      alltrue([
        for resource in keys(config.resources) :
        contains(keys(local.resource_catalogue), resource)
      ]),
      false
    )
  ])

  valid_resource_options = alltrue([
    for name, config in local.services :
    try(
      alltrue([
        for resource, settings in config.resources :
        contains(
          keys(local.resource_catalogue[resource]), "tiers"
          ) ? (
          length(keys(settings)) == 1 &&
          contains(
            keys(local.resource_catalogue[resource].tiers),
            settings.size
          )
          ) : (
          length(keys(settings)) == 1 &&
          contains(
            keys(local.resource_catalogue[resource].types),
            settings.type
          )
        )
      ]),
      false
    )
  ])

  valid_configuration_fields = alltrue([
    for name, config in local.services :
    try(
      toset(keys(config)) == toset([
        "schemaVersion",
        "service",
        "team",
        "costCentre",
        "environment",
        "request",
        "source",
        "resources",
        "image"
      ]),
      false
    )
  ])

  # Resource selection

  queue_services = {
    for name, config in local.services :
    name => {
      fifo_queue = try(
        local.resource_catalogue.queue.types[config.resources.queue.type].fifo_queue,
        false
      )
    }
    if contains(try(keys(config.resources), []), "queue")
  }

  bucket_services = {
    for name, config in local.services :
    name => {
      type = try(config.resources.bucket.type, "standard")
    }
    if contains(try(keys(config.resources), []), "bucket")
  }

  dynamodb_services = {
    for name, config in local.services :
    name => {
      size = try(config.resources.dynamodb.size, "small")
    }
    if contains(try(keys(config.resources), []), "dynamodb")
  }

  # These had their own server before the shared one existed
  own_server_services = ["custer", "pixel-wall", "promo-test"]

  postgres_services = {
    for name, config in local.services :
    name => {
      size = try(config.resources.postgres.size, "small")
    }
    if contains(try(keys(config.resources), []), "postgres") && (contains(local.own_server_services, name) || try(config.resources.postgres.size, "small") != "small")
  }

  shared_postgres_services = {
    for name, config in local.services :
    name => config
    if contains(try(keys(config.resources), []), "postgres") && !contains(local.own_server_services, name) && try(config.resources.postgres.size, "small") == "small"
  }

  identity_services = {
    for name, config in local.services :
    name => config
    if length(try(keys(config.resources), [])) > 0
  }

  # Resource tagging

  service_tags = {
    for name, config in local.services :
    name => {
      Team        = try(config.team, "")
      Service     = name
      CostCentre  = try(config.costCentre, "")
      Environment = var.environment
    }
  }

  # Resource permissions

  queue_actions = [
    "sqs:SendMessage",
    "sqs:ReceiveMessage",
    "sqs:DeleteMessage",
    "sqs:ChangeMessageVisibility",
    "sqs:GetQueueAttributes",
    "sqs:GetQueueUrl"
  ]

  queue_policies = {
    for name, queue in module.queue :
    name => {
      queue = [
        {
          Effect   = "Allow"
          Action   = local.queue_actions
          Resource = [queue.queue_arn]
        }
      ]
    }
  }

  bucket_policies = {
    for name, bucket in module.bucket :
    name => {
      bucket = [
        {
          Effect   = "Allow"
          Action   = ["s3:ListBucket"]
          Resource = [bucket.bucket_arn]
        },
        {
          Effect   = "Allow"
          Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
          Resource = ["${bucket.bucket_arn}/*"]
        }
      ]
    }
  }

  dynamodb_policies = {
    for name, table in module.dynamodb :
    name => {
      dynamodb = [
        {
          Effect = "Allow"
          Action = [
            "dynamodb:GetItem",
            "dynamodb:BatchGetItem",
            "dynamodb:PutItem",
            "dynamodb:UpdateItem",
            "dynamodb:DeleteItem",
            "dynamodb:BatchWriteItem",
            "dynamodb:ConditionCheckItem",
            "dynamodb:Query",
            "dynamodb:Scan",
            "dynamodb:DescribeTable"
          ]
          Resource = [table.table_arn, "${table.table_arn}/index/*"]
        }
      ]
    }
  }

  postgres_secret_arns = merge(
    { for name, database in module.postgres : name => database.secret_arn },
    { for name, database in module.shared_database : name => database.secret_arn }
  )

  postgres_policies = {
    for name, secret_arn in local.postgres_secret_arns :
    name => {
      postgres = [
        {
          Effect   = "Allow"
          Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
          Resource = [secret_arn]
        }
      ]
    }
  }

  service_policies = {
    for name, config in local.identity_services :
    name => merge(
      lookup(local.queue_policies, name, {}),
      lookup(local.bucket_policies, name, {}),
      lookup(local.dynamodb_policies, name, {}),
      lookup(local.postgres_policies, name, {})
    )
  }

  queue_urls = {
    for name, queue in module.queue :
    name => queue.queue_url
  }

}
