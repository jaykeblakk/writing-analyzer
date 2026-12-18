# Backend blocks can't use variables, so the bucket name is hardcoded.
# It must match the state_bucket_name output from terraform/bootstrap.
terraform {
  backend "s3" {
    bucket       = "writing-analyzer-tfstate-106933695764"
    key          = "main/terraform.tfstate"
    region       = "us-west-1"
    encrypt      = true
    use_lockfile = true
  }
}
