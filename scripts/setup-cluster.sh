#!/usr/bin/env bash
set -euo pipefail

echo "==> Creating local Kind cluster..."
kind create cluster --name taskflow --config - <<'YAML'
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
nodes:
  - role: control-plane
  - role: worker
  - role: worker
YAML

echo "==> Installing ArgoCD..."
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

echo "==> Waiting for ArgoCD to be ready..."
kubectl wait --for=condition=available deployment/argocd-server -n argocd --timeout=300s

echo "==> Installing Argo Rollouts..."
kubectl create namespace argo-rollouts
kubectl apply -n argo-rollouts -f https://github.com/argoproj/argo-rollouts/releases/latest/download/install.yaml

echo "==> Installing Ingress NGINX..."
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml
kubectl wait --for=condition=ready pod -l app.kubernetes.io/component=controller -n ingress-nginx --timeout=120s

echo "==> Getting ArgoCD admin password..."
ARGOCD_PASS=$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d)
echo "ArgoCD URL: https://localhost:8080"
echo "Username: admin"
echo "Password: $ARGOCD_PASS"

echo ""
echo "==> Port-forward ArgoCD:"
echo "    kubectl port-forward svc/argocd-server -n argocd 8080:443"
echo ""
echo "==> Apply the App-of-Apps:"
echo "    kubectl apply -f argocd/projects/taskflow.yaml"
echo "    kubectl apply -f argocd/apps/app-of-apps.yaml"
echo ""
echo "==> Setup complete!"
