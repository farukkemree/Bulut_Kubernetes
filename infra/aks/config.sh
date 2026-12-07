# Azure (AKS) ayarları. Azure for Students aboneliğine göre küçük tutuldu.
export RG="${RG:-proje7-rg}"
# Azure for Students "Allowed resource deployment regions" politikası yalnızca
# switzerlandnorth, spaincentral, polandcentral, belgiumcentral, italynorth bölgelerine
# izin veriyor (00-check.sh ile görülebilir). Bu yüzden italynorth seçildi.
export LOCATION="${LOCATION:-italynorth}"
export CLUSTER="${CLUSTER:-autoscale-aks}"
# ACR adı küresel olarak benzersiz olmalı (sadece küçük harf+rakam, 5-50 karakter).
export ACR="${ACR:?ACR adını ayarla, ör: export ACR=proje7acrfaruk}"
export IMAGE_TAG="${IMAGE_TAG:-1.0.0}"
export IMAGE="${ACR}.azurecr.io/autoscale-demo:${IMAGE_TAG}"
# Öğrenci kotası: bölge başına toplam 6 vCPU; "BS" ailesi 4, "Bsv2" ailesi 10 vCPU.
# B2s_v2 (2 vCPU, 8 GB, Bsv2 ailesi) ile 3 düğüm = 6 vCPU kotaya tam sığar.
export NODE_SIZE="${NODE_SIZE:-Standard_B2s_v2}"
export MIN_NODES="${MIN_NODES:-1}"
export MAX_NODES="${MAX_NODES:-3}"
