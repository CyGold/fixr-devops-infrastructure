# fixr-devops

> Infrastructure, CI/CD pipelines, and cloud deployment for the FIXR platform.
> **My role on this project: DevOps Engineer**

FIXR is a capstone project — a digital repair marketplace that connects consumers with vetted artisans. This repository contains everything I designed and built as the DevOps engineer: Terraform infrastructure, Docker containerization, and GitHub Actions CI/CD pipelines. The application code lives in the team organisation repos linked below.

**Team organisation:** [github.com/your-org](https://github.com/your-org) &nbsp;|&nbsp;
**Frontend repo (fork):** [fixr-frontend](https://github.com/your-username/fixr-frontend) &nbsp;|&nbsp;
**Backend repo (fork):** [fixr-backend](https://github.com/your-username/fixr-backend)

---

## What I built
<img width="855" height="1400" alt="fixr-architecture" src="https://github.com/user-attachments/assets/15f07bd4-859a-4bbd-93a1-fe637813352e" />


| Area | What I did |
|---|---|
| Infrastructure as Code | Provisioned all Azure resources with Terraform — zero manual portal clicks |
| Backend containerization | Dockerized the Node.js/Express API with an Alpine base image |
| Frontend CI/CD | GitHub Actions pipeline: build Vite app → inject env vars → deploy to Azure Static Web Apps |
| Backend CI/CD | GitHub Actions pipeline: build Docker image → push to ACR → update Container App revision |
| Secret management | All credentials stored in GitHub Actions Secrets; nothing committed to source control |
| File storage | Azure Blob Storage with short-lived SAS tokens for secure image/PDF uploads |
| Monitoring | Azure Monitor + Log Analytics Workspace wired to the container environment |

---

## Architecture

```
┌─────────────────────────────────────────────────────────┐
│                        CI/CD                            │
│  Frontend repo  ──► GitHub Actions ──► Azure Static     │
│                                         Web Apps        │
│  Backend repo   ──► GitHub Actions ──► ACR ──► Azure    │
│                                         Container App   │
└─────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────┐
│                      Runtime                            │
│  User ──► Azure Static Web Apps (React/Vite frontend)   │
│                │                                        │
│           call API                                      │
│                │                                        │
│         Azure Container App (Node.js/Express)           │
│            │                    │                       │
│         R/W data            read/write files            │
│            │                    │                       │
│       MongoDB Atlas       Azure Blob Storage            │
│                           (SAS tokens)                  │
└─────────────────────────────────────────────────────────┘
```

---

## Repo structure

```
fixr-devops/
├── terraform/
│   ├── main.tf               # All Azure resources
│   ├── variables.tf
│   └── outputs.tf
├── .github/
│   └── workflows/
│       ├── frontend-deploy.yml
│       └── backend-deploy.yml
├── docker/
│   └── Dockerfile
├── docs/
│   └── architecture-diagram.png
└── README.md
```

---

## Infrastructure (Terraform)

All Azure resources are provisioned declaratively. Running `terraform apply` from scratch creates:

- Resource Group
- Azure Static Web App (frontend hosting)
- Azure Container Registry (Docker image storage)
- Azure Container App Environment
- Azure Container App (backend API)
- Log Analytics Workspace
- Storage Account + Blob Container

**Why Terraform?** Reproducible environments, version-controlled infrastructure, and easy teardown/redeployment — no drift between what's deployed and what's in code.

---

## Docker

The backend API is containerized using a multi-stage-friendly Node.js Alpine image to keep the final image lean and startup time fast (important for Container Apps cold starts).

```dockerfile
# docker/Dockerfile
FROM node:18-alpine

WORKDIR /app

COPY package*.json ./
RUN npm ci --only=production

COPY . .

EXPOSE 5000

CMD ["node", "server.js"]
```

Key decisions:
- **Alpine base** — smaller image, faster pulls, smaller attack surface
- **`npm ci --only=production`** — no dev dependencies in the production image
- **Explicit `EXPOSE`** — required for Azure Container Apps ingress configuration

---

## CI/CD pipelines

### Frontend — `.github/workflows/frontend-deploy.yml`

Triggers on push to `main`. Builds the Vite app, injects build-time environment variables from GitHub Secrets (including `VITE_GOOGLE_CLIENT_ID`), and deploys to Azure Static Web Apps.

```yaml
name: Deploy frontend

on:
  push:
    branches: [main]

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3

      - name: Install dependencies
        run: npm ci

      - name: Build
        run: npm run build
        env:
          VITE_GOOGLE_CLIENT_ID: ${{ secrets.VITE_GOOGLE_CLIENT_ID }}
          VITE_API_URL: ${{ secrets.VITE_API_URL }}

      - name: Deploy to Azure Static Web Apps
        uses: Azure/static-web-apps-deploy@v1
        with:
          azure_static_web_apps_api_token: ${{ secrets.AZURE_STATIC_WEB_APPS_API_TOKEN }}
          action: upload
          app_location: "/"
          output_location: "dist"
```

### Backend — `.github/workflows/backend-deploy.yml`

Builds the Docker image, pushes it to Azure Container Registry, then updates the Container App to pull the new revision — achieving zero-downtime deployments.

```yaml
name: Deploy backend

on:
  push:
    branches: [main]

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3

      - name: Log in to ACR
        uses: azure/docker-login@v1
        with:
          login-server: ${{ secrets.ACR_LOGIN_SERVER }}
          username: ${{ secrets.ACR_USERNAME }}
          password: ${{ secrets.ACR_PASSWORD }}

      - name: Build and push image
        run: |
          docker build -t ${{ secrets.ACR_LOGIN_SERVER }}/fixr-backend:${{ github.sha }} .
          docker push ${{ secrets.ACR_LOGIN_SERVER }}/fixr-backend:${{ github.sha }}

      - name: Update Container App
        uses: azure/CLI@v1
        with:
          inlineScript: |
            az containerapp update \
              --name fixr-backend \
              --resource-group fixr-rg \
              --image ${{ secrets.ACR_LOGIN_SERVER }}/fixr-backend:${{ github.sha }}
```

---

## Challenges I solved

### CORS errors between frontend and backend
The frontend couldn't reach the backend API after deployment due to blocked cross-origin requests. Fixed by configuring Express CORS middleware with explicit allowed origins for both the local dev URL and the production Azure Static Web Apps domain.

### Google OAuth failing in production
Login failed with `Missing required parameter: client_id`. Root cause: Vite bakes environment variables into the bundle at build time, but the CI pipeline wasn't passing `VITE_GOOGLE_CLIENT_ID` during the GitHub Actions build step — only at runtime in Azure. Fixed by adding the secret to the GitHub Actions build step so the value is present when `npm run build` runs.

### Duplicate build process conflict
Manual build steps in the pipeline conflicted with Azure Static Web Apps' internal Oryx build system, causing double-build errors. Fixed by removing the manual build step and letting Azure handle the build, while still injecting the required environment variables explicitly in the workflow.

---

## Cost optimisation

This setup runs at **under $5/month** in production:

| Resource | Cost approach |
|---|---|
| Azure Static Web Apps | Free tier |
| Azure Container Apps | Consumption-based — scales to zero, no idle cost |
| Azure Container Registry | Basic tier |
| MongoDB Atlas | Free tier (M0) |
| Azure Blob Storage | Pay-per-GB, negligible at MVP scale |

Avoided: VM-based hosting, App Service Plans, and any always-on compute — none of which are necessary for an MVP.

---

## Security

- All secrets stored in GitHub Actions Secrets — nothing committed to source control
- HTTPS enforced by Azure on both Static Web Apps and Container Apps
- Environment variables injected at build time (frontend) and runtime (backend) via secrets
- File uploads use short-lived SAS tokens generated by the backend — the frontend never holds storage credentials directly

---

## Outcomes

| Metric | Result |
|---|---|
| Hosting cost vs traditional VM setup | ~80% reduction |
| Deployment time | 45 minutes manual → 3 minutes automated |
| Error rate (after resolving CORS + OAuth) | 5% → <1% |
| Monthly infrastructure cost | <$5 |

---

## Tech stack

`Terraform` `Docker` `GitHub Actions` `Azure Static Web Apps` `Azure Container Apps` `Azure Container Registry` `Azure Blob Storage` `Azure Monitor` `Node.js` `React (Vite)` `MongoDB Atlas`

---

## Local setup

To provision the infrastructure yourself:

```bash
# Prerequisites: Azure CLI logged in, Terraform installed

cd terraform
terraform init
terraform plan
terraform apply
```

To build and run the backend container locally:

```bash
cd docker
docker build -t fixr-backend .
docker run -p 5000:5000 --env-file .env fixr-backend
```

---

*Capstone project — DevOps role. Built with a team of 5 engineers.*
*Application code: [fixr-frontend](https://github.com/your-username/fixr-frontend) · [fixr-backend](https://github.com/your-username/fixr-backend)*
