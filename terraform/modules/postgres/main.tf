resource "aws_db_subnet_group" "this" {
  name       = local.identifier
  subnet_ids = var.private_subnet_ids

  tags = var.tags
}

resource "aws_security_group" "this" {
  name_prefix = "${local.identifier}-db-"
  description = "Postgres for ${local.identifier}. Allows port 5432 from the cluster nodes only."
  vpc_id      = var.vpc_id

  tags = merge(var.tags, { Name = "${local.identifier}-db" })

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_ingress_rule" "postgres" {
  security_group_id            = aws_security_group.this.id
  description                  = "Postgres from the cluster nodes"
  referenced_security_group_id = var.allowed_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432

  tags = var.tags
}

resource "aws_vpc_security_group_egress_rule" "nodes_to_postgres" {
  security_group_id            = var.allowed_security_group_id
  description                  = "Cluster nodes to Postgres ${local.identifier}"
  referenced_security_group_id = aws_security_group.this.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432

  tags = var.tags
}

resource "aws_db_instance" "this" {
  identifier     = local.identifier
  engine         = "postgres"
  engine_version = "17"
  instance_class = local.instance_classes[var.size]
  db_name        = local.db_name
  username       = "app_admin"

  manage_master_user_password         = true
  iam_database_authentication_enabled = true

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.this.id]
  publicly_accessible    = false

  backup_retention_period    = 7
  auto_minor_version_upgrade = true
  copy_tags_to_snapshot      = true

  deletion_protection       = var.deletion_protection_enabled
  skip_final_snapshot       = !var.final_snapshot_enabled
  final_snapshot_identifier = local.final_snapshot_identifier

  tags = var.tags

  lifecycle {
    # timestamp() changes every plan, so keep the snapshot name set when the database was created
    ignore_changes = [final_snapshot_identifier]
  }
}
