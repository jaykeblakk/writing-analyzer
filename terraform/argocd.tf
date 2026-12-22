# Argo CD keeps the cluster in sync with k8s/ on main, so a freshly built cluster deploys the app on its own
# and CI never needs access to the cluster. Reach the UI with kubectl port-forward (see README).
resource "helm_release" "argocd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = "10.20.12"
  namespace        = "argocd"
  create_namespace = true

  values = [yamlencode({
    # Not needed for a single admin user and no alerts; fewer pods to fit on the nodes
    dex           = { enabled = false }
    notifications = { enabled = false }
  })]

  depends_on = [module.eks]
}

# Registered through the argocd-apps chart rather than kubernetes_manifest, which needs the
# Application CRD to exist at plan time and would fail whenever the cluster is torn down
resource "helm_release" "argocd_apps" {
  name       = "argocd-apps"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = "2.0.10"
  namespace  = helm_release.argocd.namespace

  values = [yamlencode({
    applications = {
      writing-analyzer = {
        namespace = helm_release.argocd.namespace
        project   = "default"
        source = {
          repoURL        = var.gitops_repo_url
          targetRevision = var.gitops_branch
          path           = "k8s"
        }
        destination = {
          server    = "https://kubernetes.default.svc"
          namespace = local.app_namespace
        }
        syncPolicy = {
          automated = {
            prune    = true
            selfHeal = true
          }
        }
      }
    }
  })]

  # On destroy, the Application is removed before the namespace so Argo CD can't recreate the app mid-teardown
  depends_on = [kubernetes_namespace_v1.app]
}
