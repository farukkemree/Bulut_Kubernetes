#!/usr/bin/env bash
# AKS (ücretsiz kontrol katmanı) + Cluster Autoscaler + ACR + Container Insights
set -euo pipefail
source "$(dirname "$0")/config.sh"

az group create -n "$RG" -l "$LOCATION" -o table
az acr create -g "$RG" -n "$ACR" --sku Basic -o table

# Cluster Autoscaler profili demoda küçülmeyi daha hızlı göstermek için kısaltıldı
# (varsayılan: 10 dk bekleme).
az aks create -g "$RG" -n "$CLUSTER" -l "$LOCATION" \
  --tier free \
  --node-count "$MIN_NODES" --node-vm-size "$NODE_SIZE" --node-osdisk-size 30 \
  --enable-cluster-autoscaler --min-count "$MIN_NODES" --max-count "$MAX_NODES" \
  --cluster-autoscaler-profile scan-interval=10s scale-down-delay-after-add=3m \
      scale-down-unneeded-time=3m scale-down-utilization-threshold=0.5 \
  --attach-acr "$ACR" \
  --enable-addons monitoring \
  --load-balancer-sku standard \
  --generate-ssh-keys -o table

az aks get-credentials -g "$RG" -n "$CLUSTER" --overwrite-existing
kubectl get nodes -o wide
