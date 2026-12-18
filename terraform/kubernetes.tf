# The app namespace lives in Terraform rather than k8s/ so the GitHub Actions deploy role can be
# limited to this namespace (namespace-scoped access can't create namespaces).
# On destroy, deleting it first also removes the frontend's AWS load balancer before the VPC goes away.
resource "kubernetes_namespace_v1" "app" {
  metadata {
    name = local.app_namespace
    labels = {
      "app.kubernetes.io/name" = "writing-analyzer"
    }
  }

  depends_on = [module.eks]
}
