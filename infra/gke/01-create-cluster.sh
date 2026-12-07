#!/usr/bin/env bash
# GKE kümesini ve Artifact Registry deposunu oluşturur.
set -euo pipefail
source "$(dirname "$0")/config.sh"

gcloud config set project "$PROJECT_ID"
gcloud services enable container.googleapis.com artifactregistry.googleapis.com \
  cloudbuild.googleapis.com monitoring.googleapis.com logging.googleapis.com

gcloud artifacts repositories describe "$REPO" --location "$REGION" >/dev/null 2>&1 || \
  gcloud artifacts repositories create "$REPO" --repository-format=docker \
    --location "$REGION" --description "Proje 7 imajlari"

if [[ "$MODE" == "autopilot" ]]; then
  gcloud container clusters create-auto "$CLUSTER" --region "$REGION"
  gcloud container clusters get-credentials "$CLUSTER" --region "$REGION"
else
  # Zonal küme: GKE ücretsiz katmanı bir zonal/Autopilot kümenin yönetim ücretini karşılar.
  gcloud container clusters create "$CLUSTER" \
    --zone "$ZONE" \
    --machine-type "$MACHINE_TYPE" \
    --num-nodes "$MIN_NODES" \
    --enable-autoscaling --min-nodes "$MIN_NODES" --max-nodes "$MAX_NODES" \
    --autoscaling-profile optimize-utilization \
    --disk-size 30 --disk-type pd-standard \
    --release-channel regular \
    --monitoring=SYSTEM --logging=SYSTEM,WORKLOAD
  gcloud container clusters get-credentials "$CLUSTER" --zone "$ZONE"
fi
kubectl get nodes -o wide
