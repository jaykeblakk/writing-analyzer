# The app namespace lives in Terraform rather than k8s/ so that on destroy, deleting it removes the
# frontend's AWS load balancer (created by Argo CD's sync, unknown to Terraform) before the VPC goes away.
resource "kubernetes_namespace_v1" "app" {
  metadata {
    name = local.app_namespace
    labels = {
      "app.kubernetes.io/name" = "writing-analyzer"
    }
  }

  depends_on = [module.eks]
}
