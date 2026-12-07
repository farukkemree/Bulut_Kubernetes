#!/usr/bin/env bash
# Kurulumdan önce abonelik, kaynak sağlayıcıları ve vCPU kotasını kontrol eder.
set -euo pipefail
LOCATION="${LOCATION:-italynorth}"
az account show --query "{abonelik:name, id:id, durum:state}" -o table
for p in Microsoft.ContainerService Microsoft.ContainerRegistry Microsoft.Compute \
         Microsoft.Network Microsoft.OperationsManagement Microsoft.OperationalInsights; do
  az provider register --namespace "$p" >/dev/null
done
echo "Kaynak sağlayıcıları kaydedildi (ilk seferde birkaç dakika sürebilir)."
echo; echo "== $LOCATION bölgesinde vCPU kotası =="
az vm list-usage -l "$LOCATION" -o table \
  --query "[?contains(name.value,'cores') || contains(localName,'BS') || contains(localName,'Bsv2')].{Ad:localName, Kullanilan:currentValue, Limit:limit}"
echo; echo "Aboneliğe atanmış bölge kısıtlaması varsa izin verilen bölgeler:"
az policy assignment list --query "[].parameters.listOfAllowedLocations.value" -o tsv 2>/dev/null | tr '\t' '\n' | sort -u || true
echo; echo "Toplam bölgesel vCPU ve 'Standard BS Family' limiti en az $(( ${MAX_NODES:-3} * 2 )) olmalı (MAX_NODES x 2)."
