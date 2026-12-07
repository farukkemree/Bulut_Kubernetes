#!/usr/bin/env bash
# İmajı AKS kümesinin içinde Kaniko ile derleyip ACR'ye gönderir.
# Ne zaman? ACR Tasks yasaksa (öğrenci aboneliği) ve GitHub Actions çalışmıyorsa.
# Docker daemon gerekmez; kaynak kod tar olarak pod'un stdin'ine akıtılır.
set -euo pipefail
source "$(dirname "$0")/config.sh"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
NS=build

kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f -

# Yalnızca push yetkili ACR token'ı (01b ile oluşturulur; yoksa burada oluşturulur).
az acr token show -r "$ACR" -n github-push -o none 2>/dev/null || \
  az acr token create -r "$ACR" -n github-push --scope-map _repositories_push -o none
PASS=$(az acr token credential generate -r "$ACR" -n github-push --password2 \
  --query "passwords[?name=='password2'].value | [0]" -o tsv 2>/dev/null)
kubectl -n "$NS" create secret docker-registry acr-push \
  --docker-server="${ACR}.azurecr.io" --docker-username=github-push \
  --docker-password="$PASS" --dry-run=client -o yaml | kubectl apply -f -
unset PASS

OVERRIDES=$(cat <<JSON
{"spec":{"containers":[{"name":"kaniko","image":"gcr.io/kaniko-project/executor:latest",
 "stdin":true,"stdinOnce":true,
 "args":["--dockerfile=Dockerfile","--context=tar://stdin","--destination=${IMAGE}"],
 "volumeMounts":[{"name":"docker-config","mountPath":"/kaniko/.docker"}]}],
 "volumes":[{"name":"docker-config","secret":{"secretName":"acr-push",
   "items":[{"key":".dockerconfigjson","path":"config.json"}]}}]}}
JSON
)
kubectl -n "$NS" delete pod kaniko --ignore-not-found
tar -C "$ROOT" --exclude=.git -czf - . | kubectl -n "$NS" run kaniko --rm -i --restart=Never \
  --image=gcr.io/kaniko-project/executor:latest --overrides="$OVERRIDES"
echo "İmaj gönderildi: $IMAGE"
az acr repository show-tags -n "$ACR" --repository autoscale-demo -o table
