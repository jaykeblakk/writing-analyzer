# Deploying Writing Analyzer

This guide is for a session on AWS. First-time setup, including the state bucket and ECR, is in [terraform/IMPORT.md](./terraform/IMPORT.md).

## Prerequisites

- AWS CLI configured with `aws configure`
- Terraform 1.10 or newer
- `kubectl`
- The main stack already initialized with `terraform init` in `terraform/`

## Start the Environment

From WSL, in `terraform/`:

```bash
read -s TF_VAR_db_password && export TF_VAR_db_password
terraform plan -out=main.tfplan
terraform apply main.tfplan
```

The password must be 8 to 128 characters and cannot contain `/`, `@`, `"`, `'`, or spaces. The variable only lasts for that terminal session.

Apply builds the VPC, EKS cluster, RDS database, and Argo CD. Argo CD then deploys the app from `k8s/` on `main`. You do not need to run `kubectl apply`.

## Open the App

```bash
aws eks update-kubeconfig --name writing-analyzer --region us-west-1
kubectl -n writing-analyzer get svc writing-analyzer-frontend
```

Wait until `EXTERNAL-IP` shows a hostname. Open `http://` plus that hostname. The load balancer does not serve HTTPS.

To check the rollout:

```bash
kubectl -n argocd get applications
kubectl -n writing-analyzer get pods
```

The Argo CD app should be `Synced` and `Healthy`.

## New Images

Push a change under `backend/` or `frontend/` to `main`. GitHub Actions builds the images, commits the new tag, and Argo CD rolls it out. This usually takes a few minutes after the workflow finishes.

If the cluster is down, the images are still pushed to ECR. The next `terraform apply` deploys whatever tag is currently in `k8s/kustomization.yaml`.

## Tear Down

From `terraform/`:

```bash
terraform destroy
```

This deletes the session resources and saves an RDS snapshot. The next apply restores from that snapshot.

These stay in place:

- The RDS snapshot
- ECR images
- The CI stack and the Terraform state bucket

The deployed app currently stores uploads in memory, so those uploads are not in the snapshot.

## Troubleshooting

**Pods not starting**

```bash
kubectl -n writing-analyzer get pods
kubectl -n writing-analyzer describe pod <pod-name>
kubectl -n writing-analyzer logs <pod-name>
```

**The page loads, but upload returns 404**

Check the frontend nginx config. `/api/stats` has to be forwarded with the full path.

**No database persistence**

That is expected until the `writing-analyzer-db` Secret exists. `k8s/db-secret.yaml.example` shows the fields the backend reads. Do not commit a filled-in secret.
