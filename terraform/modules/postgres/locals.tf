locals {
  identifier                = "${var.service}-${var.environment}"
  db_name                   = replace(var.service, "-", "_")
  final_snapshot_identifier = "${var.service}-${var.environment}-final-${formatdate("YYYYMMDDhhmmss", timestamp())}"

  instance_classes = {
    small  = "db.t4g.micro"
    medium = "db.t4g.medium"
    large  = "db.t4g.large"
  }
}
