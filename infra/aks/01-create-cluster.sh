#!/usr/bin/env bash
# AKS (ücretsiz kontrol katmanı) + Cluster Autoscaler + ACR
set -euo pipefail
source "$(dirname "$0")/config.sh"
az group create -n "$RG" -l "$LOCATION"
az acr create -g "$RG" -n "$ACR" --sku Basic
az aks create -g "$RG" -n "$CLUSTER" --tier free \
  --node-count "$MIN_NODES" --node-vm-size "$NODE_SIZE" \
  --enable-cluster-autoscaler --min-count "$MIN_NODES" --max-count "$MAX_NODES" \
  --attach-acr "$ACR" --enable-azure-monitor-metrics --generate-ssh-keys
az aks get-credentials -g "$RG" -n "$CLUSTER" --overwrite-existing
kubectl get nodes -o wide
echo "ACR: $ACR"
