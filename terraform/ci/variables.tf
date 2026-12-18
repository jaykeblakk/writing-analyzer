variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-west-1"
}

variable "cluster_name" {
  description = "Name of the EKS cluster the deploy job targets (created by the main stack)"
  type        = string
  default     = "writing-analyzer"
}

variable "github_repository" {
  description = "GitHub repository (owner/name) allowed to push images to ECR"
  type        = string
  default     = "jaykeblakk/writing-analyzer"
}

variable "github_branch" {
  description = "Branch allowed to assume the CI role"
  type        = string
  default     = "main"
}

variable "ecr_images_to_keep" {
  description = "Number of tagged images to keep per ECR repository"
  type        = number
  default     = 10
}
