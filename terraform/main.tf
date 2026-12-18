locals {
  tags = {
    created-by = "writing-analyzer"
    env        = var.cluster_name
  }

  # Must match the namespace in the k8s/ manifests
  app_namespace = "writing-analyzer"
}