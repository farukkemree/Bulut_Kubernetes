# Deney özeti

- Süre: 23.5 dakika
- Pod sayısı: min 1, max 12
- Düğüm sayısı: min 1, max 3
- İlk pod artışı: 2.1. dk
- İlk Pending pod: 2.1. dk
- İlk yeni düğüm: 3.5. dk

## Maliyet (yalnızca düğüm/VM ücreti)

- Düğüm saatlik fiyatı: 0.045 USD
- Otomatik ölçekleme ile kullanılan düğüm-saat: 0.96 → **0.043 USD**
- Sürekli 3 düğüm açık olsaydı: 1.17 düğüm-saat → **0.053 USD**
- Tasarruf: 18.6%
- Aylık (730 saat) karşılaştırma, boşta 1 düğüm vs sabit 3 düğüm: 32.85 USD vs 98.55 USD

## Yanıt süresi (k6)

- Toplam istek: 13283
- p50: 3447 ms, p95: 10811 ms, p99: 14289 ms
- Hata oranı: 0.96%
- En yüksek p95 (10 sn'lik dilim): 24328 ms
