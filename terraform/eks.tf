# Created by terraform/ci; the deploy job in .github/workflows/build-push.yml runs as this role
data "aws_iam_role" "github_actions" {
  name = "writing-analyzer-github-actions-ecr-push"
}

# Created in the IAM console; .github/workflows/terraform-plan.yml runs as this role on pull requests
data "aws_iam_role" "github_actions_plan" {
  name = "writing-analyzer-pull-request-plan"
}

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.29.0"

  name                                     = var.cluster_name
  kubernetes_version                       = var.cluster_version
  endpoint_public_access                   = true
  enable_cluster_creator_admin_permissions = true

  # EKS Auto Mode - AWS manages compute, networking, storage
  # general-purpose uses smallest compliant instances (t3a.medium, t3.medium, m5.large, etc.)
  compute_config = {
    enabled    = true
    node_pools = ["general-purpose"]
  }

  access_entries = merge(
    {
      for i, arn in var.cluster_admin_principal_arns : "admin-${i}" => {
        principal_arn = arn
        type          = "STANDARD"
        policy_associations = {
          admin = {
            policy_arn   = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
            access_scope = { type = "cluster" }
          }
        }
      }
    },
    {
      # Edit rights (deployments, services, etc.) only inside the app namespace
      github_actions_deploy = {
        principal_arn = data.aws_iam_role.github_actions.arn
        type          = "STANDARD"
        policy_associations = {
          edit = {
            policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSEditPolicy"
            access_scope = {
              type       = "namespace"
              namespaces = [local.app_namespace]
            }
          }
        }
      }
      # Read-only so pull request plans can refresh Kubernetes resources (no access to Secrets)
      github_actions_plan = {
        principal_arn = data.aws_iam_role.github_actions_plan.arn
        type          = "STANDARD"
        policy_associations = {
          view = {
            policy_arn   = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSViewPolicy"
            access_scope = { type = "cluster" }
          }
        }
      }
    }
  )

  addons = {
    vpc-cni = {
      most_recent    = true
      before_compute = true
    }
    coredns = {
      most_recent = true
    }
  }

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  tags = local.tags
}
