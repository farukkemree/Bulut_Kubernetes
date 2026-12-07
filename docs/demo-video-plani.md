# Demo videosu planı (8–10 dk, kendi sesinle)

| Süre | Ne gösterilecek | Ne anlatılacak |
|---|---|---|
| 0:00–1:00 | README başlığı, mimari diyagram | Projenin amacı, HPA ve Cluster Autoscaler farkı |
| 1:00–2:30 | Google Cloud konsolu: GKE kümesi, düğüm havuzu (autoscaling 1–4), Artifact Registry | Hangi servisi neden seçtin, zonal Standard küme ve ücretsiz katman |
| 2:30–4:00 | `app/main.py`, `k8s/deployment.yaml`, `k8s/hpa.yaml` | Kodu kendin açıkla: CPU yoğun uç nokta, requests/limits, HPA hedefi %50, behavior ayarları |
| 4:00–7:00 | 3 terminal: k6 çalışıyor, `watch` ile HPA/pod/düğüm, Pending podlar, yeni düğümün gelişi; konsolda Düğümler sekmesi | Ölçekleme zinciri: CPU ↑ → HPA → Pending → yeni VM |
| 7:00–8:00 | Yük bitince podların ve düğümlerin azalması (gerekirse hızlandırılmış kayıt) | Neden küçülme bilinçli olarak yavaş |
| 8:00–9:30 | `results/autoscaling.png`, `results/summary.md`, Faturalandırma raporu | Yanıt süresi grafiği, maliyet karşılaştırması, sonuç |
| 9:30–10:00 | `99-delete-all.sh` çalıştırılması | Kaynakların silinmesi |

İpucu: Düğüm küçülmesi 10+ dakika sürebilir; kaydı durdurup sonra devam ettirmek veya o kısmı hızlandırmak yeterli.
