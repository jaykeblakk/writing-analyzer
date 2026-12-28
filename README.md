# Writing Analyzer

A web app that reads a PDF, shows writing stats, and compares them with the previous upload. It also tracks progress toward 100,000 words.

## How It Works

1. You upload a PDF.
2. The browser extracts the text and calculates the stats. The PDF itself is not sent to the server.
3. The frontend sends those stats to `POST /api/stats`.
4. The backend saves them, replacing the previous upload, and returns the differences.

## Tech Stack

**Frontend:** React 19, TypeScript, Vite, `pdfjs-dist`

**Backend:** Node.js, Express 5, PostgreSQL with an in-memory fallback

## Local Setup

You need Node.js 18 or newer.

### Backend

```bash
cd backend
npm install
npm start
```

The API listens on port 3001. With no database settings, it stores the last upload in memory.

To use PostgreSQL, create `backend/.env`:

```env
DB_HOST=localhost
DB_PORT=5432
DB_NAME=writing_analyzer
DB_USER=postgres
DB_PASSWORD=your-local-password
DB_SSL=false
PORT=3001
```

The table is created on startup. You can also run `backend/schema.sql` yourself.

### Frontend

```bash
cd frontend
npm install
npm run dev
```

The dev server calls `http://localhost:3001`. To point it somewhere else, set `VITE_API_URL` in `frontend/.env`.

## AWS

The environment is meant to be turned on and off. Terraform builds the VPC, EKS cluster, and RDS database. Argo CD deploys the app. Destroying the environment keeps an RDS snapshot and restores it the next time you apply.

First-time setup is in [terraform/IMPORT.md](./terraform/IMPORT.md). Day-to-day apply and destroy steps are in [DEPLOY.md](./DEPLOY.md).

The deployed backend does not use RDS yet. The database is created, but the `writing-analyzer-db` Secret is not, so uploads are stored in memory and are lost when the environment is destroyed.

### Images and Deploys

A push to `main` that changes `backend/` or `frontend/` runs `.github/workflows/build-push.yml`:

1. Both images are built and pushed to ECR, tagged with the commit SHA.
2. That SHA is committed to `k8s/kustomization.yaml`.
3. Argo CD sees the commit and rolls out the new images.

GitHub Actions does not connect to the cluster. To see what is deployed, check `k8s/kustomization.yaml`. To roll back, revert the "Deploy" commit.

A pull request that changes the main Terraform stack runs `.github/workflows/terraform-plan.yml` and posts the plan on the pull request. Apply is still manual, so a merge cannot start a cluster by itself.

### Argo CD UI

The UI is not public. With the cluster running:

```bash
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
kubectl -n argocd port-forward svc/argocd-server 8080:443
```

Open https://localhost:8080, accept the certificate warning, and sign in as `admin`.

## More Documentation

- [ARCHITECTURE.md](./ARCHITECTURE.md): how the app and AWS pieces fit together
- [PROBLEM_SOLVING.md](./PROBLEM_SOLVING.md): decisions and problems from building this
- [DEPLOY.md](./DEPLOY.md): start, open, and tear down the AWS environment
- [terraform/IMPORT.md](./terraform/IMPORT.md): first-time Terraform setup

## Project Structure

```
writing-analyzer/
├── frontend/          React app, nginx config, Dockerfile
├── backend/           Express API, database layer, Dockerfile
├── k8s/               Kubernetes manifests and Kustomize image tags
├── terraform/         VPC, EKS, RDS, and Argo CD
├── terraform/ci/      ECR and the GitHub Actions role
├── terraform/bootstrap/  S3 bucket for Terraform state
├── .github/workflows/ Image builds and Terraform plans
├── DEPLOY.md
├── ARCHITECTURE.md
├── PROBLEM_SOLVING.md
└── README.md
```
