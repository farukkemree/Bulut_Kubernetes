#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/config.sh"
az group delete -n "$RG" --yes --no-wait
echo "Kaynak grubu siliniyor. AKS'nin oluşturduğu MC_* grubu da otomatik silinir."
