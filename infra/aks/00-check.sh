#!/usr/bin/env bash
# Kurulumdan önce abonelik, kaynak sağlayıcıları ve vCPU kotasını kontrol eder.
set -euo pipefail
LOCATION="${LOCATION:-spaincentral}"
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
echo; echo "== AKS'in $LOCATION bölgesinde izin verdiği 2 çekirdekli VM boyutları =="
az group create -n "${RG:-proje7-rg}" -l "$LOCATION" -o none   # ücretsiz, deneme için gerekli
# Geçersiz bir boyutla deneme yapılır; Azure hata mesajında izinli boyutları listeler, küme oluşmaz.
az aks create -g "${RG:-proje7-rg}" -n boyut-deneme -l "$LOCATION" --node-vm-size Standard_Yok1 --no-wait 2>&1 >/dev/null \
  | grep -oE 'standard_[a-z0-9_]+' | grep -E '^standard_(b2|d2|f2)' | sort -u | tr '\n' ' '; echo
