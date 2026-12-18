output "github_actions_role_arn" {
  description = "Set this as the AWS_ROLE_ARN repository secret in GitHub"
  value       = aws_iam_role.github_actions_ecr_push.arn
}

output "ecr_repository_urls" {
  description = "ECR repository URLs for the Kubernetes manifests"
  value       = { for service, repo in aws_ecr_repository.this : service => repo.repository_url }
}
