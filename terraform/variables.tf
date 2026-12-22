variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-west-1"
}

variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
  default     = "writing-analyzer"
}

variable "cluster_version" {
  description = "Kubernetes version for the EKS cluster"
  type        = string
  default     = "1.35"
}

variable "cluster_admin_principal_arns" {
  description = "IAM principal ARNs (users or roles) granted cluster admin access, in addition to whoever runs Terraform. Include your console user so CloudShell can run kubectl."
  type        = list(string)
  default     = ["arn:aws:iam::106933695764:user/cobycarter"]
}

variable "gitops_repo_url" {
  description = "Git repository Argo CD syncs the k8s/ manifests from (must be public, or Argo CD needs credentials)"
  type        = string
  default     = "https://github.com/jaykeblakk/writing-analyzer.git"
}

variable "gitops_branch" {
  description = "Branch Argo CD syncs from"
  type        = string
  default     = "main"
}

variable "db_name" {
  description = "Name of the PostgreSQL database"
  type        = string
  default     = "writing_analyzer"
}

variable "db_username" {
  description = "Master username for the RDS PostgreSQL instance"
  type        = string
  default     = "postgres"
}

variable "db_password" {
  description = "Master password for the RDS PostgreSQL instance (required only when creating a fresh DB without a snapshot)"
  type        = string
  sensitive   = true
  default     = null
}

variable "delete_old_snapshot_after_restore" {
  description = "If true, deletes the previous snapshot via AWS CLI after the DB has been restored from it (keeps only 1 snapshot at a time)."
  type        = bool
  default     = true
}



