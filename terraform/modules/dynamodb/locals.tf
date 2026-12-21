locals {
  table_name = "${var.service}-${var.environment}"

  max_request_units = {
    small  = 100
    medium = 1000
    large  = 4000
  }
}
