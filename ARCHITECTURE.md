# Architecture

Writing Analyzer has a browser app, a small API, and an AWS environment that can be destroyed when it is not in use.

## Overview

- **Frontend:** React and TypeScript, built with Vite, served by nginx
- **Backend:** Express API that saves the latest stats and compares them with the previous upload
- **Storage:** PostgreSQL when database settings are present, otherwise memory
- **Cluster:** Amazon EKS, deployed by Argo CD
- **Images:** Amazon ECR, built by GitHub Actions

## Request Flow

```
Browser
  -> load balancer
  -> frontend pod (nginx)
       /        serves the React app
       /api/    forwards to the backend pod
  -> backend pod
       saves stats and returns the comparison
```

The frontend does the PDF work. The browser extracts text with `pdfjs-dist`, calculates the stats, and sends only the numbers to the API. The upload limit in the UI is 50MB, and the API accepts a JSON body up to 1MB.

## Frontend

- `App.tsx` holds the result, loading, and error state
- `FileUpload.tsx` validates the PDF, extracts text, and calls `/api/stats`
- `analyzeWriting.ts` calculates word, sentence, paragraph, and character counts
- `StatsDisplay.tsx` shows the stats and any increases since the last upload
- `ProgressBar.tsx` shows progress toward 100,000 words

In production, nginx serves the built files and proxies `/api/` to `writing-analyzer-backend.writing-analyzer.svc.cluster.local:3001`. The backend address is stored in a variable so nginx looks it up at request time. The proxy forwards `$request_uri` so the full path, such as `/api/stats`, is kept.

## Backend

`server.js` exposes two routes:

- `POST /api/stats` saves the new stats and returns the differences
- `GET /api/health` returns `{ status: "ok" }`

`database.js` uses PostgreSQL when `DB_HOST`, `DB_USER`, and `DB_PASSWORD` are set. Otherwise it keeps one upload in memory.

The `writing_uploads` table keeps a single row. Each save deletes the old row and inserts the new one. The schema is in `backend/schema.sql`.

On EKS, the backend reads those database settings from the `writing-analyzer-db` Secret. That Secret is not created yet, so the deployed app currently uses memory.

## AWS Layout

Region: `us-west-1`

- A VPC with public and private subnets in two availability zones
- An EKS Auto Mode cluster, with nodes in the private subnets
- RDS PostgreSQL in the private subnets
- An internet-facing load balancer created by the frontend Service
- Two ECR repositories, `writing-analyzer-backend` and `writing-analyzer-frontend`

The EKS API endpoint is public. The app itself is public through the load balancer. Use `http://`, not `https://`. The load balancer listens on port 80.

## Terraform

State is stored in S3. There are three stacks:

- **`terraform/bootstrap`:** creates the state bucket. Run once.
- **`terraform/ci`:** ECR repositories and the GitHub Actions role. This stays up between sessions.
- **`terraform/`:** VPC, EKS, RDS, the app namespace, and Argo CD. This is the stack that is applied and destroyed.

Destroying the main stack saves a final RDS snapshot. The next apply finds that snapshot and restores it, then deletes the old snapshot.

## Deploys

GitHub Actions builds images and commits the image tag to Git. Argo CD watches `k8s/` on `main` and applies it.

```
push to main
  -> build and push images to ECR
  -> commit the commit SHA into k8s/kustomization.yaml
  -> Argo CD syncs k8s/ to the cluster
```

Kustomize rewrites the image names in the manifests to the ECR images and the committed tag. A new cluster deploys the app on its own, because Argo CD is installed by Terraform and syncs from Git.

Pull requests that change the main Terraform stack get a plan comment. GitHub Actions does not run `terraform apply`.

## Security

- PDF files stay in the browser. Only stats are sent to the API.
- Database credentials are not committed. Locally they can live in `.env`. On the cluster they belong in a Kubernetes Secret.
- GitHub Actions signs in to AWS with OIDC and short-lived credentials. No AWS access keys are stored in GitHub.
- The CI role can push to ECR. It cannot access the cluster.
- Argo CD's UI is reached with `kubectl port-forward`.

## Current Gaps

- The deployed backend is not connected to RDS yet.
- The load balancer is HTTP only.
- `terraform apply` is run by hand.
