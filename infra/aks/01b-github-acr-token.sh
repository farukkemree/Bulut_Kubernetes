#!/usr/bin/env bash
# ACR'de sadece push yetkili bir token oluşturur ve GitHub deposuna secret olarak yazar.
# Parola ekrana basılmaz, doğrudan "gh secret set"e aktarılır. Önce: gh auth login
set -euo pipefail
source "$(dirname "$0")/config.sh"
REPO="${GH_REPO:?GitHub deposu, ör: export GH_REPO=kullanici/Bulut_Kubernetes}"
LOGIN_SERVER="${ACR}.azurecr.io"

az acr token create -r "$ACR" -n github-push --scope-map _repositories_push -o none 2>/dev/null || true
PASS=$(az acr token credential generate -r "$ACR" -n github-push --password1 --query "passwords[0].value" -o tsv)

gh variable set ACR_LOGIN_SERVER -R "$REPO" -b "$LOGIN_SERVER"
gh secret set ACR_USERNAME -R "$REPO" -b "github-push"
printf '%s' "$PASS" | gh secret set ACR_PASSWORD -R "$REPO"
echo "Tamam. Şimdi: gh workflow run build-push-acr.yml -R $REPO"
