#!/usr/bin/env bash
# 20 USD bütçe ve %50/%90/%100 e-posta uyarısı tanımlar.
# Faturalandırma hesabı kimliği: gcloud billing accounts list
set -euo pipefail
BILLING_ACCOUNT="${1:?Kullanım: $0 <FATURALANDIRMA_HESABI_ID>}"
gcloud services enable billingbudgets.googleapis.com
gcloud billing budgets create --billing-account "$BILLING_ACCOUNT" \
  --display-name "proje7-butce" --budget-amount 20USD \
  --threshold-rule percent=0.5 --threshold-rule percent=0.9 --threshold-rule percent=1.0
