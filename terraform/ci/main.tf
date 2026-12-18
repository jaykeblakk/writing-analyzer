# Long-lived CI resources (ECR + GitHub OIDC role).
# Kept separate from the parent stack, which is destroyed between sessions.

locals {
  tags = {
    created-by = "writing-analyzer"
    env        = "ci"
  }

  services = ["backend", "frontend"]
}
