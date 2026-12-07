#!/usr/bin/env bash
# AKS (ücretsiz kontrol katmanı) + Cluster Autoscaler + ACR + Container Insights
set -euo pipefail
source "$(dirname "$0")/config.sh"

az group create -n "$RG" -l "$LOCATION" -o table
az acr create -g "$RG" -n "$ACR" --sku Basic -o table

# Container Insights varsayılan olarak East US'te bir Log Analytics çalışma alanı açmaya
# çalışır; öğrenci politikası buna izin vermediği için (RequestDisallowedByAzure)
# çalışma alanını izinli bölgede kendimiz oluşturuyoruz.
WS_ID=$(az monitor log-analytics workspace create -g "$RG" -n proje7-logs -l "$LOCATION" \
  --retention-time 30 --query id -o tsv)

# Cluster Autoscaler profili demoda küçülmeyi daha hızlı göstermek için kısaltıldı
# (varsayılan: 10 dk bekleme).
az aks create -g "$RG" -n "$CLUSTER" -l "$LOCATION" \
  --tier free \
  --node-count "$MIN_NODES" --node-vm-size "$NODE_SIZE" --node-osdisk-size 30 \
  --enable-cluster-autoscaler --min-count "$MIN_NODES" --max-count "$MAX_NODES" \
  --cluster-autoscaler-profile scan-interval=10s scale-down-delay-after-add=3m \
      scale-down-unneeded-time=3m scale-down-utilization-threshold=0.5 \
  --attach-acr "$ACR" \
  --enable-addons monitoring --workspace-resource-id "$WS_ID" \
  --load-balancer-sku standard \
  --generate-ssh-keys -o table

az aks get-credentials -g "$RG" -n "$CLUSTER" --overwrite-existing
kubectl get nodes -o wide
