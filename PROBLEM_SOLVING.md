# Problem Solving Log

A running log of architectural and infrastructure challenges encountered while building and deploying **Writing Analyzer**, along with the step-by-step iterations taken to solve them.

---

## 1. Cost-Effective Ephemeral RDS PostgreSQL with Automated Snapshots

### The Problem
The Writing Analyzer needs to compare the current manuscript upload against the previous upload. While PostgreSQL on AWS RDS handles this persistence easily, keeping an RDS instance running 24/7 for an app used intermittently adds unnecessary ongoing compute costs.

**Goal:**
- Spin up an RDS PostgreSQL database via Terraform only when needed.
- Automatically save a snapshot when tearing down the infrastructure (`terraform destroy`) so we only pay pennies for snapshot storage between sessions.
- Automatically restore from that snapshot the next time we spin the environment back up (`terraform apply`), without manual steps or variable toggling.

### Step-by-Step Solution

#### Step 1: Basic RDS Instance with Manual Snapshot Variables
We started by creating `terraform/rds.tf` with a single-AZ `db.t4g.micro` PostgreSQL instance in the VPC's private subnets, setting `backup_retention_period = 0` (to avoid extra automated backup costs) and configuring final snapshots on destroy:
- Set `skip_final_snapshot = false` and `final_snapshot_identifier = var.db_final_snapshot_identifier`.
- Added `snapshot_identifier = var.db_snapshot_identifier` so a snapshot name could be passed in to restore the database.

**Limitation discovered:**
1. AWS RDS refuses to overwrite an existing snapshot with the same name on `terraform destroy`, causing a naming collision on the second teardown.
2. Users had to manually copy/paste snapshot identifiers into `terraform.tfvars` between runs.

#### Step 2: Auto-Timestamped Snapshot Names & `aws_db_snapshot` Lookup
To eliminate manual snapshot naming collisions:
- Added the `hashicorp/time` provider and a `time_static` resource (`time_static.db_snapshot_suffix`) to generate a unique timestamped snapshot name on each deployment (`writing-analyzer-snapshot-YYYYMMDDhhmmss`).
- Added a `data "aws_db_snapshot" "latest"` block with `most_recent = true` to automatically look up the newest manual snapshot for `writing-analyzer-db`.
- Added a `terraform_data.delete_old_snapshot` resource with a `local-exec` provisioner (`aws rds delete-db-snapshot`) so once the database is restored from a snapshot, the old snapshot is cleaned up automatically.

**Limitation discovered:**
Terraform's native `data "aws_db_snapshot"` throws a hard error (`Your query returned no results`) on the very first run when no snapshot exists yet, which still required a manual `restore_from_snapshot = false / true` boolean toggle after the first deployment.

#### Step 3: Hands-Free Snapshot Detection (`external` Data Source)
To remove the boolean toggle completely and make both first-run creation and subsequent restores 100% automatic:
- Replaced `data "aws_db_snapshot"` with `data "external" "latest_db_snapshot"` using the `hashicorp/external` provider.
- The external data source queries AWS CLI (`aws rds describe-db-snapshots`) for the newest `available` manual snapshot of `writing-analyzer-db` and returns JSON `{"snapshot_id": "..."}`—or `{"snapshot_id": ""}` if none exists yet.
- In `terraform/rds.tf`:
  - **First run (`snapshot_id == ""`)**: `local.restored_snapshot_id` evaluates to `null`, so `aws_db_instance.this` provisions a fresh PostgreSQL database using `var.db_name`, `var.db_username`, and `var.db_password`.
  - **Teardown (`terraform destroy`)**: RDS saves the database state to `writing-analyzer-snapshot-<timestamp>`.
  - **Every subsequent run (`snapshot_id != ""`)**: `local.restored_snapshot_id` automatically points to the latest snapshot, RDS restores the database from it, and `terraform_data.delete_old_snapshot` deletes the consumed snapshot once the DB is online.
