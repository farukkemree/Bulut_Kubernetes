#!/usr/bin/env bash
# Aboneliğe 20 USD aylık bütçe ve %50/%90 e-posta uyarısı tanımlar.
# Not: Azure for Students'ta kredi bitince abonelik durur, karttan ücret çekilmez.
# Bütçe yine de harcamayı erken görmek için tanımlanır. Komut desteklenmezse
# Portal > Cost Management > Budgets ekranından aynısı yapılabilir.
set -euo pipefail
EMAIL="${1:?Kullanım: $0 <e-posta>}"
SUB=$(az account show --query id -o tsv)
START=$(date -u +%Y-%m-01)
az rest --method put \
  --url "https://management.azure.com/subscriptions/${SUB}/providers/Microsoft.Consumption/budgets/proje7-butce?api-version=2023-11-01" \
  --body "{
    \"properties\": {
      \"category\": \"Cost\", \"amount\": 20, \"timeGrain\": \"Monthly\",
      \"timePeriod\": {\"startDate\": \"${START}T00:00:00Z\"},
      \"notifications\": {
        \"yuzde50\": {\"enabled\": true, \"operator\": \"GreaterThan\", \"threshold\": 50, \"contactEmails\": [\"${EMAIL}\"]},
        \"yuzde90\": {\"enabled\": true, \"operator\": \"GreaterThan\", \"threshold\": 90, \"contactEmails\": [\"${EMAIL}\"]}
      }
    }
  }"
echo "Bütçe oluşturuldu."
