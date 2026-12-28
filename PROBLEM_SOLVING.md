# Problem Solving Log

This is a log of the problems I solved while working on this project. Most of them are about keeping costs down while still keeping a proper architecture or reaching a certain goal. The problems are not in any particular order.

## 1. Cost-Effective RDS Postgres

**Problem**

I wanted a database that kept the last piece I uploaded, so the app could compare it with the next upload. Local storage wouldn't work, because I spin the cluster up and down constantly to avoid costs. The database gets spun up and down with it, so I needed a way to keep the data without paying for a database that sits idle.

**Decision**

I take a snapshot of the database as I destroy it, and I restore from that snapshot the next time I spin it back up. Terraform does both of these on its own. Destroy saves a final snapshot with a unique name, and the next apply looks for that snapshot and restores it. Once the restore is done, the old snapshot is deleted so I only keep one.

**Result**

While the environment is down, I only pay for the snapshot storage instead of a running RDS database. I keep the most recent copy of the data, not a history of every past version. The backend is not connected to this database yet. It still uses in-memory storage until I add the `writing-analyzer-db` Secret.

## 2. Public vs Private EKS API Endpoint

**Problem**

I had to decide whether the EKS API endpoint should be public or private. This is the endpoint that `kubectl` and Terraform use to talk to the cluster. It is separate from the public load balancer that serves the app.

**Decision**

I considered putting an EC2 instance inside the VPC so I could reach a private endpoint. That would have meant more Terraform, and another machine to keep track of and troubleshoot. I also considered AWS CloudShell, but that would have added more networking setup for a small project. I made the endpoint public so GitHub Actions could deploy to the cluster.

**Result**

The EKS API endpoint is public. That was the simpler choice for this project. Now that Argo CD deploys from inside the cluster, GitHub Actions no longer needs that access, so I could make the endpoint private later. In a real business setup, I would keep it private and use a controlled way to reach it.

## 3. IAM Inline Policy Limits

**Problem**

IAM inline policies on a user have a combined limit of 2,048 characters. I wasn't aware of this when I started, and I hit that limit while adding permissions to the Terraform service account.

**Decision**

I moved those permissions into managed policies. A managed policy can be up to 6,144 characters, and a user can have several of them attached.

**Result**

The permissions fit, and they are easier to manage because they are grouped into separate policies instead of one oversized inline policy.

## 4. Migrating from HCP Terraform to GitHub Actions + AWS S3

**Problem**

This project used HCP Terraform for its state and automation. HCP Terraform was compromised on Dec 9, 2026, so I no longer wanted to keep anything there.

**Decision**

I moved the Terraform state into an S3 bucket. I needed a small bootstrap stack to create that bucket first, because Terraform needs the bucket to exist before it can store state in it. I also rotated any credentials HCP Terraform had held. For GitHub Actions, I used OIDC so the workflows can assume an IAM role and get short-lived credentials. I did not store AWS access keys in GitHub.

**Result**

State lives in S3, with encryption and locking. GitHub Actions builds and pushes images, and it runs `terraform plan` on pull requests. I chose not to have GitHub Actions run `terraform apply`, so a merge can't start a cluster I didn't mean to pay for.

## 5. Tags and Provenance

**Problem**

Once images were being pushed to ECR automatically, I noticed extra untagged entries next to each image. The default build setting added a provenance record. The tag pointed at an index, and the actual image was stored as a separate untagged entry.

**Decision**

I set `provenance: false` in the GitHub Actions build step. Each push now stores one plain image, with the commit SHA and `latest` tagged directly on it.

**Result**

The lifecycle policy can clean up leftover untagged entries without putting the tagged image at risk. Untagged images are deleted after 1 day, and only the 10 most recent images are kept. That keeps ECR storage costs down.

## 6. Public Repo and Secret Values

**Problem**

The repo is public, so I had to decide whether secret values could be seen there.

**Decision**

I kept secrets out of the repo. The database password is passed in at apply time, GitHub Actions uses OIDC instead of stored AWS keys, and the Terraform state is in a private, encrypted S3 bucket.

**Result**

Nothing sensitive is committed. Terraform also hides sensitive values in its plan and apply output. That hiding does not apply to the state file itself, which is why the state bucket stays private. The plan comment on a pull request can still show resource names, ARNs, and the account ID, which I accepted for this project.

## 7. Argo CD and Removing CI Access

**Problem**

GitHub Actions used to deploy to the cluster with `kubectl`. That worked while the cluster was up, but I tear the cluster down most of the time. When I built it again, the cluster came up empty until I ran a deploy. I also didn't want GitHub Actions to run `terraform apply` on merge, because that could build a cluster I forgot about and leave it running.

**Decision**

I had Terraform install Argo CD in the cluster. After CI pushes new images, it commits the new image tag to `k8s/kustomization.yaml`. Argo CD watches that folder and deploys whatever tag is committed there. I removed the deploy job from GitHub Actions and took away the CI role's access to the cluster.

**Result**

A newly built cluster deploys the app on its own. The CI role can only push images to ECR. Git records which image is deployed, so I can see what is running and roll back by reverting a commit.

## 8. Nginx Dropping the API Path

**Problem**

The frontend loaded, but uploading a file failed with a 404. The backend itself was working. Nginx was forwarding `POST /api/stats` to the backend as `/api/`, and the backend had no route for that.

**Decision**

The earlier nginx change stored the backend address in a variable so it could be looked up at request time. When `proxy_pass` uses a variable and also includes a path, nginx sends only that path. I changed it to forward `$request_uri`, which is the original request path.

**Result**

`/api/stats` reaches the backend unchanged, and uploads work again.
