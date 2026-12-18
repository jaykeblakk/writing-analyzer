output "state_bucket_name" {
  description = "Must match the bucket in the backend blocks of terraform/backend.tf and terraform/ci/backend.tf"
  value       = aws_s3_bucket.tfstate.bucket
}
