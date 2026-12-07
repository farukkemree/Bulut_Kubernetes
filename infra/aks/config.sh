# Azure (AKS) ayarları. Azure for Students aboneliğine göre küçük tutuldu.
export RG="${RG:-proje7-rg}"
# Öğrenci aboneliklerinde izin verilen bölgeler kısıtlı olabilir. Hata alırsan
# 00-check.sh'nin listelediği bölgelerden birini seç: export LOCATION=...
export LOCATION="${LOCATION:-westeurope}"
export CLUSTER="${CLUSTER:-autoscale-aks}"
# ACR adı küresel olarak benzersiz olmalı (sadece küçük harf+rakam, 5-50 karakter).
export ACR="${ACR:?ACR adını ayarla, ör: export ACR=proje7acrfaruk}"
export IMAGE_TAG="${IMAGE_TAG:-1.0.0}"
export IMAGE="${ACR}.azurecr.io/autoscale-demo:${IMAGE_TAG}"
# B2s: 2 vCPU, 4 GB. 3 düğüm = 6 vCPU; öğrenci kotasına sığar.
export NODE_SIZE="${NODE_SIZE:-Standard_B2s}"
export MIN_NODES="${MIN_NODES:-1}"
export MAX_NODES="${MAX_NODES:-3}"
