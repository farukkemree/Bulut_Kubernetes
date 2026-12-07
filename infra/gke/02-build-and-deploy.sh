#!/usr/bin/env bash
# İmajı Cloud Build ile derleyip Artifact Registry'ye iter, manifestleri uygular.
# Yerelde Docker kurulu olması gerekmez.
set -euo pipefail
source "$(dirname "$0")/config.sh"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

gcloud builds submit "$ROOT" --tag "$IMAGE"

kubectl apply -f "$ROOT/k8s/namespace.yaml"
sed "s#IMAGE_PLACEHOLDER#${IMAGE}#" "$ROOT/k8s/deployment.yaml" | kubectl apply -f -
kubectl apply -f "$ROOT/k8s/service.yaml" -f "$ROOT/k8s/hpa.yaml" -f "$ROOT/k8s/pdb.yaml"
kubectl -n autoscale-demo rollout status deploy/autoscale-demo --timeout=300s

echo "Dış IP bekleniyor..."
for _ in $(seq 1 60); do
  IP=$(kubectl -n autoscale-demo get svc autoscale-demo -o jsonpath='{.status.loadBalancer.ingress[0].ip}' || true)
  [[ -n "$IP" ]] && break; sleep 5
done
echo "Uygulama adresi: http://${IP}/"
echo "Deneme: curl \"http://${IP}/work?n=1000000\""
