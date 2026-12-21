resource "terraform_data" "service_validation" {
  lifecycle {
    precondition {
      condition     = local.valid_schema_versions
      error_message = "Unsupported service configuration schema version."
    }

    precondition {
      condition     = local.valid_service_names
      error_message = "Invalid, reserved or mismatched service name."
    }

    precondition {
      condition     = local.valid_environments
      error_message = "Service environment must match its configuration directory."
    }

    precondition {
      condition     = local.valid_teams
      error_message = "Service must belong to an approved team."
    }

    precondition {
      condition     = local.valid_cost_centres
      error_message = "Service cost centre must match its team."
    }

    precondition {
      condition     = local.valid_resource_types
      error_message = "Service requests an unsupported resource type."
    }

    precondition {
      condition     = local.valid_resource_options
      error_message = "Service requests an unsupported resource option."
    }

    precondition {
      condition     = local.valid_configuration_fields
      error_message = "Service configuration contains missing or unexpected fields."
    }
  }
}