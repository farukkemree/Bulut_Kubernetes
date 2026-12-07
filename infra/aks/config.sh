# Azure (AKS) yedek planı ayarları
export RG="${RG:-proje7-rg}"
export LOCATION="${LOCATION:-westeurope}"
export CLUSTER="${CLUSTER:-autoscale-aks}"
export ACR="${ACR:-proje7acrDEGISTIR}"   # küresel benzersiz, sadece küçük harf+rakam (ör. proje7acrfaruk)
export IMAGE_TAG="${IMAGE_TAG:-1.0.0}"
export NODE_SIZE="${NODE_SIZE:-Standard_B2s}"
export MIN_NODES="${MIN_NODES:-1}"
export MAX_NODES="${MAX_NODES:-3}"
