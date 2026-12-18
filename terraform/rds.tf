# Records the creation time of this DB deployment so the final snapshot gets a unique timestamped name
resource "time_static" "db_snapshot_suffix" {}

locals {
  db_identifier     = "${var.cluster_name}-db"
  final_snapshot_id = "${var.cluster_name}-snapshot-${formatdate("YYYYMMDDhhmmss", time_static.db_snapshot_suffix.rfc3339)}"

  # Automatically detected snapshot ID (empty string if none exists yet)
  detected_snapshot_id = data.external.latest_db_snapshot.result.snapshot_id
  restored_snapshot_id = local.detected_snapshot_id != "" && local.detected_snapshot_id != "None" ? local.detected_snapshot_id : null
}

# Queries AWS for the newest manual snapshot of writing-analyzer-db.
# Unlike aws_db_snapshot data source (which errors if 0 snapshots exist), this returns "" on first run.
data "external" "latest_db_snapshot" {
  # replace() strips CR characters so the script still runs if this file is checked out with CRLF line endings
  program = [
    "sh",
    "-c",
    replace(<<-EOT
      SNAP=$(aws rds describe-db-snapshots \
        --region "${var.aws_region}" \
        --db-instance-identifier "${local.db_identifier}" \
        --snapshot-type manual \
        --query "reverse(sort_by(DBSnapshots[?Status=='available'], &SnapshotCreateTime))[0].DBSnapshotIdentifier" \
        --output text 2>/dev/null || echo "")
      if [ "$SNAP" = "None" ] || [ -z "$SNAP" ]; then
        printf '{"snapshot_id":""}\n'
      else
        printf '{"snapshot_id":"%s"}\n' "$SNAP"
      fi
    EOT
    , "\r", ""),
  ]
}

resource "aws_db_subnet_group" "this" {
  name       = "${var.cluster_name}-db-subnet-group"
  subnet_ids = module.vpc.private_subnets

  tags = local.tags
}

resource "aws_security_group" "rds" {
  name        = "${var.cluster_name}-rds-sg"
  description = "Allow PostgreSQL traffic from within the VPC (EKS pods/nodes)"
  vpc_id      = module.vpc.vpc_id

  ingress {
    description = "PostgreSQL from VPC"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [module.vpc.vpc_cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = local.tags
}

resource "aws_db_instance" "this" {
  identifier     = local.db_identifier
  engine         = "postgres"
  instance_class = "db.t4g.micro"

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  # Used on first run when no snapshot exists; ignored when restoring from a snapshot
  db_name  = local.restored_snapshot_id == null ? var.db_name : null
  username = local.restored_snapshot_id == null ? var.db_username : null
  password = var.db_password

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false
  multi_az               = false

  # Automatically restores from the latest snapshot if one exists in AWS, or creates fresh if null
  snapshot_identifier = local.restored_snapshot_id

  # Automatically take a uniquely-named final snapshot when destroying
  skip_final_snapshot       = false
  final_snapshot_identifier = local.final_snapshot_id

  # Skip automated rolling backups to avoid extra backup storage costs
  backup_retention_period = 0

  tags = local.tags

  lifecycle {
    # Prevent Terraform from recreating the live DB if snapshot state changes while running
    ignore_changes = [snapshot_identifier, db_name, username]
  }
}

# Automatically delete the old snapshot once the new DB has finished restoring from it
resource "terraform_data" "delete_old_snapshot" {
  count = local.restored_snapshot_id != null && var.delete_old_snapshot_after_restore ? 1 : 0

  triggers_replace = [
    aws_db_instance.this.id,
    local.restored_snapshot_id,
  ]

  provisioner "local-exec" {
    command = "aws rds delete-db-snapshot --region ${var.aws_region} --db-snapshot-identifier ${local.restored_snapshot_id} || true"
  }

  depends_on = [aws_db_instance.this]
}
