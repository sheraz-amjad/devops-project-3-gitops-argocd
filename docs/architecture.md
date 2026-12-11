# Architecture

## GitOps Flow

```
Developer pushes code
       │
       ▼
┌─────────────────┐     ┌──────────────────┐     ┌─────────────────┐
│  CI Pipeline    │────→│  Build & Push     │────→│ Update Image    │
│  (GitHub Actions│     │  Docker Image     │     │ Tag in Git      │
│   validates     │     │  to GHCR          │     │ (Kustomize)     │
│   manifests)    │     └──────────────────┘     └────────┬────────┘
└─────────────────┘                                       │
                                                          ▼
┌─────────────────┐     ┌──────────────────┐     ┌─────────────────┐
│  Kubernetes     │◀────│  ArgoCD Syncs    │◀────│  Git Repo       │
│  Cluster        │     │  Desired State   │     │  (Single Source  │
│                 │     │  Automatically   │     │   of Truth)     │
└─────────────────┘     └──────────────────┘     └─────────────────┘
```

## App-of-Apps Pattern

```
argocd/apps/app-of-apps.yaml  (root Application)
       │
       ├──→ taskflow-dev.yaml      → k8s/overlays/dev/
       ├──→ taskflow-staging.yaml  → k8s/overlays/staging/
       └──→ taskflow-prod.yaml     → k8s/overlays/prod/
```

One root Application manages all environment Applications. Adding a new environment = adding one YAML file.

## Kustomize Overlay Strategy

```
k8s/base/              (shared manifests)
├── deployment.yaml
├── service.yaml
├── configmap.yaml
├── ingress.yaml
├── hpa.yaml
├── pdb.yaml
├── networkpolicy.yaml
└── kustomization.yaml

k8s/overlays/
├── dev/        1 replica, small resources, debug logging
├── staging/    2 replicas, medium resources, info logging
└── prod/       3 replicas, large resources, canary rollouts, TLS
```

## Canary Deployment (Production)

```
Step 1: 10% traffic → canary (2 min pause)
Step 2: Analysis — check success rate ≥ 95%
Step 3: 30% traffic → canary (2 min pause)
Step 4: 60% traffic → canary (2 min pause)
Step 5: 100% traffic → promote
```

If analysis fails at any step, automatic rollback to stable version.

## Environment Comparison

| | Dev | Staging | Prod |
|---|-----|---------|------|
| Replicas | 1 | 2 | 3 |
| CPU Request | 50m | 100m | 250m |
| Memory Limit | 256Mi | 512Mi | 1Gi |
| Sync Policy | Auto prune + heal | Auto prune + heal | Auto heal, manual prune |
| Deployment | Standard | Standard | Canary (Argo Rollouts) |
| TLS | No | No | Yes |
| Network Policy | Yes | Yes | Yes |
| PDB | Yes | Yes | Yes |

## Security Decisions

| Decision | Why |
|----------|-----|
| Non-root containers | Principle of least privilege |
| Network policies | Only allow expected traffic flows |
| PodDisruptionBudget | At least 1 pod always running during node drains |
| ServiceAccount per app | RBAC isolation |
| Sealed Secrets (recommended) | Encrypt secrets in Git |
| Kubesec scanning in CI | Catch misconfigurations before deploy |
| Prod: manual prune only | Prevent accidental resource deletion |
