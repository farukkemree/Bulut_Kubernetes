#!/usr/bin/env bash
# Deney bitince TÜM kaynakları siler (küme saatlik ücretlendirilir!).
set -euo pipefail
source "$(dirname "$0")/config.sh"
kubectl delete ns autoscale-demo --ignore-not-found --wait=true || true  # yük dengeleyiciyi serbest bırakır
if [[ "$MODE" == "autopilot" ]]; then
  gcloud container clusters delete "$CLUSTER" --region "$REGION" --quiet
else
  gcloud container clusters delete "$CLUSTER" --zone "$ZONE" --quiet
fi
gcloud artifacts repositories delete "$REPO" --location "$REGION" --quiet
echo "Kalan disk/IP var mı kontrol:"
gcloud compute disks list; gcloud compute addresses list; gcloud compute forwarding-rules list
