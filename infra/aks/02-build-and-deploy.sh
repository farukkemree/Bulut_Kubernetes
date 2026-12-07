#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/config.sh"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
IMAGE="${ACR}.azurecr.io/autoscale-demo:${IMAGE_TAG}"
az acr build -r "$ACR" -t "autoscale-demo:${IMAGE_TAG}" "$ROOT"
kubectl apply -f "$ROOT/k8s/namespace.yaml"
sed "s#IMAGE_PLACEHOLDER#${IMAGE}#" "$ROOT/k8s/deployment.yaml" | kubectl apply -f -
kubectl apply -f "$ROOT/k8s/service.yaml" -f "$ROOT/k8s/hpa.yaml" -f "$ROOT/k8s/pdb.yaml"
kubectl -n autoscale-demo rollout status deploy/autoscale-demo --timeout=300s
kubectl -n autoscale-demo get svc autoscale-demo -w
