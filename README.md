# GitOps Kubernetes Platform with ArgoCD

A production-grade GitOps platform using ArgoCD's App-of-Apps pattern, Kustomize overlays for multi-environment management, Argo Rollouts for canary deployments, and Helm charts — with Git as the single source of truth.

## Architecture

```
Git Push → CI Validates Manifests → ArgoCD Detects Drift → Syncs to Cluster
```

```
App-of-Apps (root)
  ├── taskflow-dev      → k8s/overlays/dev/
  ├── taskflow-staging  → k8s/overlays/staging/
  └── taskflow-prod     → k8s/overlays/prod/ (+ Canary Rollouts)
```

## Tech Stack

| Layer | Technology |
|-------|-----------|
| GitOps | ArgoCD (App-of-Apps pattern) |
| Manifests | Kustomize (base + overlays) |
| Helm | Reusable chart with values per env |
| Canary Deployments | Argo Rollouts (10% → 30% → 60% → 100%) |
| Analysis | Prometheus-based success rate check |
| CI | GitHub Actions (validate, lint, kubeconform, kubesec) |
| Image Update | Automated Kustomize image tag updates |
| Cluster | Kind (local) / EKS (production) |
| Security | NetworkPolicy, PDB, non-root, Kubesec |

## Project Structure

```
├── k8s/
│   ├── base/                    # Shared Kubernetes manifests
│   │   ├── deployment.yaml
│   │   ├── service.yaml
│   │   ├── configmap.yaml
│   │   ├── ingress.yaml
│   │   ├── hpa.yaml
│   │   ├── pdb.yaml
│   │   ├── networkpolicy.yaml
│   │   └── kustomization.yaml
│   └── overlays/
│       ├── dev/                 # 1 replica, debug, minimal resources
│       ├── staging/             # 2 replicas, info logging
│       └── prod/                # 3 replicas, canary rollout, TLS
├── argocd/
│   ├── projects/taskflow.yaml   # ArgoCD project + RBAC
│   └── apps/
│       ├── app-of-apps.yaml     # Root Application
│       ├── taskflow-dev.yaml
│       ├── taskflow-staging.yaml
│       └── taskflow-prod.yaml
├── helm/taskflow/               # Helm chart alternative
├── .github/workflows/
│   ├── gitops-ci.yml            # Validate manifests on PR
│   └── image-update.yml         # Update image tags via dispatch
├── scripts/
│   └── setup-cluster.sh         # One-command local setup
└── docs/
    └── architecture.md
```

## Quick Start

### 1. Create local cluster with ArgoCD

```bash
chmod +x scripts/setup-cluster.sh
./scripts/setup-cluster.sh
```

### 2. Access ArgoCD UI

```bash
kubectl port-forward svc/argocd-server -n argocd 8080:443
# Open https://localhost:8080
# Login: admin / (password printed by setup script)
```

### 3. Deploy the App-of-Apps

```bash
kubectl apply -f argocd/projects/taskflow.yaml
kubectl apply -f argocd/apps/app-of-apps.yaml
```

ArgoCD will automatically sync all three environments.

### 4. Watch a canary rollout (prod)

```bash
kubectl argo rollouts get rollout taskflow-backend-rollout -n taskflow-prod --watch
```

## Canary Deployment Strategy

Production uses Argo Rollouts with a 5-step canary:

| Step | Traffic | Action |
|------|---------|--------|
| 1 | 10% → canary | Pause 2 minutes |
| 2 | — | Prometheus analysis (success rate >= 95%) |
| 3 | 30% → canary | Pause 2 minutes |
| 4 | 60% → canary | Pause 2 minutes |
| 5 | 100% → canary | Promote to stable |

If analysis fails → automatic rollback to the previous stable version.

## CI Pipeline

On every PR:
1. **Kustomize build** — Validates all overlays render
2. **Helm lint** — Validates Helm chart
3. **Kubeconform** — Validates against K8s 1.31 schemas
4. **Kubesec** — Security scan on prod manifests

## Updating an Image

Trigger the GitHub Actions workflow manually:

```bash
gh workflow run image-update.yml -f image_tag=v1.2.0 -f environment=staging
```

This commits the new tag to Git → ArgoCD detects the change → auto-syncs the cluster.

## Key Design Decisions

See [docs/architecture.md](docs/architecture.md) for details.

- **App-of-Apps** — One root Application manages all environments
- **Kustomize over raw YAML** — DRY manifests, environment-specific patches
- **Git as source of truth** — No `kubectl apply` from local machines
- **Canary only in prod** — Dev/staging use standard deployments for speed
- **Auto sync + self-heal** — Cluster always matches Git state
- **Prod: auto heal, manual prune** — Self-corrects drift but won't delete resources without review

## License

MIT
