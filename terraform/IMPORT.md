# Importing Existing Resources into Terraform

If you get errors like "EntityAlreadyExists" when running Terraform, the resource exists in AWS but not in Terraform state. Run these imports **once** before applying.

## Prerequisites

- AWS CLI v2 configured with access keys via `aws configure` (see "Configuring AWS Credentials" below)
- The state bucket created by `terraform/bootstrap` (see "First-Time Setup" below)
- Run `terraform init` in the stack's directory, which connects to its state in S3:
  ```bash
  cd terraform
  terraform init
  ```

## Configuring AWS Credentials

Create an access key for your IAM user (IAM → Users → your user → Security credentials → Create access key), then store it locally:

```bash
aws configure
# AWS Access Key ID:     <your access key ID>
# AWS Secret Access Key: <your secret access key>
# Default region name:   us-west-1
# Default output format: json

aws sts get-caller-identity   # confirm you're using the right account and user
```

This writes the keys to `~/.aws/credentials`, which Terraform and the `aws` CLI calls in `rds.tf` both read automatically.

Access keys don't expire on their own. Rotate them periodically, and deactivate them in IAM immediately if they may have been exposed.

## First-Time Setup (Run Once, In This Order)

State for `terraform/` and `terraform/ci/` lives in an S3 bucket, so that bucket has to exist first:

```bash
# 1. Create the state bucket (this stack keeps its own small state file locally)
cd terraform/bootstrap
terraform init
terraform apply
# Confirm the state_bucket_name output matches the bucket in terraform/backend.tf and terraform/ci/backend.tf

# 2. Create the ECR repos + GitHub OIDC role
cd ../ci
terraform init
# If the ECR repos already exist in AWS, run the imports in
# "Import Existing ECR Repositories and GitHub OIDC Provider" below before applying
terraform apply
# Copy the github_actions_role_arn output into the AWS_ROLE_ARN secret in GitHub

# 3. Initialize the main stack (VPC, EKS, RDS); apply/destroy it per session from here
cd ..
terraform init
```

The bootstrap state file (`terraform/bootstrap/terraform.tfstate`) is git-ignored. If it's lost, the bucket is unaffected; re-create the state with `terraform import aws_s3_bucket.tfstate <bucket-name>`.

## Import the Node Group IAM Role

If you see: `Role with name writing-analyzer-eks-cluster-role already exists`

```bash
terraform import 'module.eks.module.eks_managed_node_group.aws_iam_role.this["default"]' writing-analyzer-eks-cluster-role
```

## Import the Full Cluster (if created manually)

If importing an entirely manually-created cluster:

```bash
# Cluster
terraform import 'module.eks.aws_eks_cluster.this[0]' writing-analyzer

# Node group
terraform import 'module.eks.module.eks_managed_node_group.aws_eks_node_group.this["default"]' writing-analyzer:default

# Node group IAM role (if it exists)
terraform import 'module.eks.module.eks_managed_node_group.aws_iam_role.this["default"]' writing-analyzer-eks-cluster-role
```

## Import Existing ECR Repositories and GitHub OIDC Provider (`terraform/ci`)

If you created the ECR repositories manually (per `DEPLOY.md`), or your AWS account already has a GitHub OIDC provider, import them into the CI stack before the first apply:

```bash
cd terraform/ci

terraform import 'aws_ecr_repository.this["backend"]' writing-analyzer-backend
terraform import 'aws_ecr_repository.this["frontend"]' writing-analyzer-frontend

# Only if the OIDC provider already exists in the account
terraform import aws_iam_openid_connect_provider.github arn:aws:iam::<ACCOUNT_ID>:oidc-provider/token.actions.githubusercontent.com
```

## After Import

Run `terraform plan` to verify. Terraform should show no changes (or only minor drift) for the imported resources.
