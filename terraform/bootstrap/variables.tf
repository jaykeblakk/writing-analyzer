variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-west-1"
}

variable "state_version_retention_days" {
  description = "Days to keep old (noncurrent) versions of state files"
  type        = number
  default     = 90
}
