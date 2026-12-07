#!/usr/bin/env bash
# Manifestleri uygular. İmaj, GitHub Actions (build-push-acr.yml) ile ACR'ye gönderilir.
# ACR Tasks'ın açık olduğu aboneliklerde USE_ACR_TASKS=1 ile imaj burada da derlenebilir.
set -euo pipefail
source "$(dirname "$0")/config.sh"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

if [[ "${USE_ACR_TASKS:-0}" == "1" ]]; then
  az acr build -r "$ACR" -t "autoscale-demo:${IMAGE_TAG}" "$ROOT"
fi
az acr repository show-tags -n "$ACR" --repository autoscale-demo -o tsv | grep -qx "$IMAGE_TAG" \
  || { echo "HATA: $IMAGE ACR'de yok. Önce GitHub Actions iş akışını çalıştır."; exit 1; }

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
