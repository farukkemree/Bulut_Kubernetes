# Yönetilen Kubernetes Kümesinde Otomatik Ölçekleme

**Bulut Bilişim Dersi – Proje 7 (Konteyner ve orkestrasyon)**

Bu depo, bir REST API'nin Google Kubernetes Engine (GKE) üzerinde çalıştırılmasını ve yük arttıkça **hem pod sayısının (Horizontal Pod Autoscaler) hem de kümedeki sanal makine sayısının (Cluster Autoscaler)** otomatik artıp yük bitince azalmasını gösterir. Yük k6 ile üretilir; pod/düğüm sayısı, CPU kullanımı ve yanıt süresi ölçülerek grafiklenir ve ölçeklemenin maliyete etkisi analiz edilir.

Bu README aynı zamanda proje raporudur.

> ⚠️ **"SONUÇ_YAZ" ile işaretli alanlar deney yapıldıktan sonra gerçek ölçümlerle doldurulacaktır.** `monitoring/plot_results.py` çıktısı (`results/summary.md`) bu alanlar için gereken sayıları üretir.

---

## İçindekiler

1. [Amaç](#1-amaç)
2. [Mimari](#2-mimari)
3. [Kullanılan bulut servisleri ve seçim gerekçeleri](#3-kullanılan-bulut-servisleri-ve-seçim-gerekçeleri)
4. [Depo yapısı](#4-depo-yapısı)
5. [Kurulum](#5-kurulum)
6. [Deney yöntemi](#6-deney-yöntemi)
7. [Sonuçlar](#7-sonuçlar)
8. [Maliyet analizi](#8-maliyet-analizi)
9. [Güvenlik ve dayanıklılık](#9-güvenlik-ve-dayanıklılık)
10. [Kaynakların silinmesi](#10-kaynakların-silinmesi)
11. [Karşılaşılan sorunlar ve çıkarımlar](#11-karşılaşılan-sorunlar-ve-çıkarımlar)
12. [Yapay zekâ kullanım beyanı](#12-yapay-zekâ-kullanım-beyanı)

---

## 1. Amaç

Bulutun en önemli vaatlerinden biri **esnekliktir (elasticity)**: kaynaklar talebe göre artar ve azalır, kullanılmayan kapasite için ödeme yapılmaz. Bu projenin amaçları:

- Bir uygulamayı Docker imajı olarak paketleyip bulutta yönetilen bir Kubernetes kümesine kurmak,
- Uygulama katmanında **HPA** ile CPU kullanımına göre pod sayısını otomatik ayarlamak,
- Altyapı katmanında **Cluster Autoscaler** ile podlar sığmadığında kümeye yeni sanal makine (düğüm) eklemek, yük bitince boşalan düğümleri silmek,
- k6 ile kontrollü yük üretip ölçeklemenin **ne kadar hızlı** gerçekleştiğini ve **yanıt süresine** etkisini ölçmek,
- Otomatik ölçeklemenin, sabit kapasiteye göre **maliyete etkisini** sayısal olarak göstermek.

## 2. Mimari

```mermaid
flowchart LR
    subgraph Yerel["Öğrenci bilgisayarı / Cloud Shell"]
        K6["k6 yük testi"]
        COL["collect-metrics.sh<br/>(kubectl ile 5 sn'de bir ölçüm)"]
        PLOT["plot_results.py<br/>grafik + maliyet"]
    end

    subgraph GCP["Google Cloud (europe-west1)"]
        CB["Cloud Build"] -->|imaj| AR["Artifact Registry<br/>autoscale-repo"]
        LB["Cloud Load Balancing<br/>(Service type=LoadBalancer)"]
        subgraph GKE["GKE kümesi: autoscale-cluster"]
            CP["Yönetilen kontrol katmanı<br/>(API server, metrics-server)"]
            HPA["HPA<br/>CPU hedefi %50<br/>2–30 pod"]
            CA["Cluster Autoscaler<br/>1–4 düğüm"]
            subgraph NP["Düğüm havuzu (e2-standard-2 VM'ler)"]
                P1["Pod"]
                P2["Pod"]
                P3["Pod ..."]
            end
        end
        MON["Cloud Monitoring<br/>& Cloud Logging"]
    end

    K6 -->|HTTP GET /work| LB --> P1 & P2 & P3
    AR -->|imaj çekme| NP
    HPA -->|replika sayısını değiştirir| NP
    CA -->|Pending pod varsa VM ekler,<br/>boş düğümü siler| NP
    CP --- HPA
    CP --- CA
    NP -->|metrik / log| MON
    COL -->|kubectl| CP
    COL --> PLOT
    K6 -->|k6.csv| PLOT
```

**Ölçekleme zinciri nasıl çalışır?**

1. k6 isteği artırır → podların CPU kullanımı yükselir.
2. `metrics-server` her ~15 saniyede pod CPU'sunu ölçer; **HPA** ortalama kullanım `%50`'yi (pod başına 125m CPU) aştığında hedef replika sayısını `ceil(mevcut × kullanım / hedef)` formülüyle artırır.
3. Yeni podlar mevcut düğümlere sığmazsa **Pending** durumda kalır.
4. **Cluster Autoscaler** Pending podları görür, düğüm havuzuna yeni VM ekler (genellikle 1–2 dakika). Podlar yeni düğüme yerleşir.
5. Yük bitince HPA podları azaltır (120 sn stabilizasyon penceresi). Kullanımı düşük kalan düğümler Cluster Autoscaler tarafından boşaltılıp silinir (`optimize-utilization` profili ile birkaç dakika içinde).

## 3. Kullanılan bulut servisleri ve seçim gerekçeleri

| Servis | Görevi | Neden |
|---|---|---|
| **Google Kubernetes Engine (Standard, zonal)** | Yönetilen Kubernetes kümesi | Kontrol katmanını Google yönetir. GKE ücretsiz katmanı, faturalandırma hesabı başına bir zonal veya Autopilot kümenin yönetim ücretini karşılar. Zonal Standard kümede Cluster Autoscaler açıkça yapılandırılır (min/max düğüm), bu da düğüm ölçeklemesini grafikte net gösterir. |
| **GKE Cluster Autoscaler** | Düğüm (VM) sayısını 1–4 arasında ayarlar | Projenin istediği altyapı seviyesinde ölçekleme. |
| **Horizontal Pod Autoscaler** | Pod sayısını 2–30 arasında ayarlar | Uygulama seviyesinde ölçekleme. |
| **Artifact Registry** | Docker imajlarının tutulduğu kayıt deposu | GKE ile aynı bölgede, IAM ile entegre. |
| **Cloud Build** | İmajı bulutta derler | Öğrencinin bilgisayarında Docker kurulu olması gerekmez. |
| **Cloud Load Balancing** | Dışarıdan erişilen IP | `Service type: LoadBalancer` ile otomatik oluşur. |
| **Cloud Monitoring / Logging** | Küme ve pod metrikleri, loglar | Konsoldan CPU, düğüm sayısı ve pod grafikleri izlenir. |
| **k6** | Yük testi | Doküman tarafından önerilen araç; aşamalı yük profili tanımlanabilir. |

**Neden AWS değil?** Proje tanımında yalnızca AKS ve GKE seçenekleri yer alıyor. Google Cloud'un yeni hesaplara verdiği 300 USD deneme kredisi ve GKE ücretsiz katmanı nedeniyle GKE seçildi. Azure for Students hesabı olanlar için `infra/aks/` altında aynı deneyi AKS'te (ücretsiz kontrol katmanı) kuran betikler de vardır.

**Standard mı Autopilot mu?** Doküman GKE Autopilot'u da önerir. Autopilot'ta düğümleri tamamen Google yönetir ve düğüm ölçekleme kendiliğinden olur; fakat kullanıcı min/max düğüm ayarı yapamaz. Bu projede Cluster Autoscaler davranışını açıkça göstermek için varsayılan olarak **Standard zonal** küme kullanılır. `MODE=autopilot` ile aynı betikler Autopilot kümesi kurar.

**Uygulama:** `app/main.py` içindeki FastAPI servisi `/work?n=1000000` isteğinde n'ye kadar asal sayıları saf Python döngüsüyle sayar. Bilerek CPU yoğun yazılmıştır, böylece her istek ölçülebilir CPU tüketir ve HPA tetiklenir. Yanıtta isteği işleyen pod ve düğüm adı döner; yük dengelemenin farklı podlara dağıldığı buradan görülebilir.

## 4. Depo yapısı

```
├── app/                    FastAPI uygulaması ve birim testleri
├── Dockerfile              Root olmayan kullanıcıyla çalışan imaj
├── k8s/                    namespace, deployment, service, hpa, pdb
├── infra/gke/              GKE kurulum, dağıtım, bütçe uyarısı ve silme betikleri
├── infra/aks/              Azure AKS yedek planı betikleri
├── loadtest/               k6 yük testi senaryoları
├── monitoring/             Ölçüm toplama ve grafik/maliyet betikleri
├── results/                Deney çıktıları (grafikler, özet)
├── docs/                   Ekran görüntüleri
└── .github/workflows/ci.yml  Test + Docker derleme + manifest doğrulama
```

## 5. Kurulum

### 5.1 Ön koşullar

- Google Cloud hesabı ve faturalandırması açık bir proje (deneme kredisi yeterli).
- **Google Cloud Shell** kullanmak en kolayıdır: `gcloud`, `kubectl`, `git` hazır gelir. k6 kurulumu:
  ```bash
  sudo gpg -k && sudo gpg --no-default-keyring --keyring /usr/share/keyrings/k6-archive-keyring.gpg \
    --keyserver hkp://keyserver.ubuntu.com:80 --recv-keys C5AD17C747E3415A3642D57D77C6C491D6AC1D69
  echo "deb [signed-by=/usr/share/keyrings/k6-archive-keyring.gpg] https://dl.k6.io/deb stable main" | sudo tee /etc/apt/sources.list.d/k6.list
  sudo apt-get update && sudo apt-get install -y k6
  ```

### 5.2 Bütçe uyarısı (maliyet sürprizine karşı)

```bash
gcloud billing accounts list               # ACCOUNT_ID'yi al
./infra/gke/budget-alert.sh <ACCOUNT_ID>   # 20 USD bütçe, %50/%90/%100 e-posta uyarısı
```

### 5.3 Kümeyi kur ve uygulamayı dağıt

```bash
git clone <bu-depo> && cd <bu-depo>
export PROJECT_ID=<google-cloud-proje-kimliğin>
./infra/gke/01-create-cluster.sh       # ~5-8 dk: Artifact Registry + GKE (1-4 düğüm autoscaler)
./infra/gke/02-build-and-deploy.sh     # Cloud Build ile imaj + kubectl apply, sonunda dış IP'yi yazar
```

Doğrulama:

```bash
export BASE_URL=http://<DIS_IP>
curl "$BASE_URL/work?n=1000000"
kubectl -n autoscale-demo get deploy,pods,hpa,svc
kubectl get nodes
k6 run -e BASE_URL=$BASE_URL loadtest/k6-smoke.js
```

### 5.4 Yerelde çalıştırma (isteğe bağlı)

```bash
pip install -r app/requirements-dev.txt
python -m pytest -q app/tests
uvicorn app.main:app --port 8080
```

## 6. Deney yöntemi

Üç terminal açılır (Cloud Shell'de sekme olarak):

```bash
# Terminal 1 – küme durumunu 5 sn'de bir kaydet
./monitoring/collect-metrics.sh results/cluster.csv

# Terminal 2 – canlı izleme (videoda gösterilecek)
watch -n 2 'kubectl -n autoscale-demo get hpa; echo; kubectl get nodes; echo; kubectl -n autoscale-demo get pods -o wide | head -40'

# Terminal 3 – yük testi (~13 dk)
k6 run -e BASE_URL=$BASE_URL --out csv=results/k6.csv loadtest/k6-autoscale.js
```

k6 bittikten sonra düğümlerin azaldığını görmek için Terminal 1 **10–15 dakika daha** açık bırakılır, sonra `Ctrl+C` ile durdurulur. Ardından:

```bash
pip install -r monitoring/requirements.txt
python monitoring/plot_results.py --cluster results/cluster.csv --k6 results/k6.csv \
  --node-price 0.067 --max-nodes 4 --out results/
```

**Yük profili (`loadtest/k6-autoscale.js`):**

| Aşama | Süre | Sanal kullanıcı | Beklenen davranış |
|---|---|---|---|
| Isınma | 1 dk | 0 → 10 | 2 pod yeterli |
| Artış | 2 dk | 10 → 50 | HPA pod ekler |
| Yoğun yük | 3 dk | 50 → 120 | Podlar sığmaz → Pending → yeni düğüm |
| Tepe | 5 dk | 120 | Sistem dengeye oturur |
| Düşüş | 2 dk | 120 → 0 | Pod sayısı azalır |
| (izleme) | 10–15 dk | 0 | Boş düğümler silinir |

**Konfigürasyon özeti:**

| Parametre | Değer |
|---|---|
| Pod kaynak isteği / limiti | 250m CPU, 256Mi / 500m CPU, 256Mi |
| HPA hedefi | Ortalama CPU %50, min 2 / max 30 pod |
| HPA scale-up | 15 sn'de %100 veya 4 pod (hangisi büyükse) |
| HPA scale-down | 120 sn stabilizasyon, 30 sn'de en fazla %50 azaltma |
| Düğüm tipi | e2-standard-2 (2 vCPU, 8 GB) |
| Cluster Autoscaler | min 1 / max 4 düğüm, profil `optimize-utilization` |
| Bölge | europe-west1-b |

## 7. Sonuçlar

![Otomatik ölçekleme grafiği](results/autoscaling.png)

*Şekil 1 – Üstten alta: hazır/hedef/bekleyen pod sayısı, düğüm sayısı, ortalama CPU, yanıt süresi (p50/p95) ve istek hızı.* (SONUÇ_YAZ: grafik deneyden sonra eklenecek)

| Ölçüm | Değer |
|---|---|
| Pod sayısı (min → max) | SONUÇ_YAZ |
| Düğüm sayısı (min → max) | SONUÇ_YAZ |
| Yük başlangıcından ilk pod artışına kadar geçen süre | SONUÇ_YAZ |
| İlk Pending pod'dan yeni düğümün Ready olmasına kadar geçen süre | SONUÇ_YAZ |
| Yük bitiminden pod sayısının min'e dönmesine kadar | SONUÇ_YAZ |
| Yük bitiminden düğüm sayısının min'e dönmesine kadar | SONUÇ_YAZ |
| Toplam istek / hata oranı | SONUÇ_YAZ |
| Yanıt süresi p50 / p95 / p99 | SONUÇ_YAZ |
| Ölçekleme sırasındaki en yüksek p95 (10 sn'lik dilim) | SONUÇ_YAZ |

**Yorum (deneyden sonra doldurulacak):** Yanıt süresinin yeni düğüm gelene kadar yükselip düğüm eklendikten sonra düştüğü, düğüm eklemenin pod eklemeye göre neden daha yavaş olduğu (VM açılışı + imaj çekme) ve ölçek küçültmenin neden bilinçli olarak yavaş tutulduğu (dalgalanmayı/flapping önlemek) burada tartışılır.

**Konsol ekran görüntüleri** (`docs/` klasörüne eklenecek):
- GKE → Kümeler → autoscale-cluster → Düğümler sekmesi (düğüm sayısının arttığı an)
- GKE → İş yükleri → autoscale-demo → Gözlemlenebilirlik (CPU ve replika grafiği)
- Cloud Monitoring → Metrics Explorer: `kubernetes.io/node/cpu/allocatable_utilization`
- Faturalandırma → Raporlar (harcama özeti)

## 8. Maliyet analizi

Ölçeklemenin maliyete etkisi, `plot_results.py` tarafından şu şekilde hesaplanır:

- **Otomatik ölçekleme maliyeti** = Σ (her ölçüm aralığındaki düğüm sayısı × aralık süresi) × düğüm saatlik fiyatı
- **Sabit kapasite maliyeti** = tepe yük için gereken düğüm sayısı (4) × toplam süre × saatlik fiyat

Fiyat varsayımları (europe-west1, isteğe bağlı fiyatlandırma, deney tarihinde [GCP fiyat sayfasından](https://cloud.google.com/compute/vm-instance-pricing) kontrol edilmeli):

| Kalem | Fiyat |
|---|---|
| e2-standard-2 düğüm | ~0.067 USD/saat |
| GKE küme yönetim ücreti | 0.10 USD/saat, ücretsiz katman ile ilk zonal küme için 0 |
| 30 GB standart disk (düğüm başına) | ~0.04 USD/GB-ay |
| Yük dengeleyici kuralı | ~0.025 USD/saat |

**Deney sonucu:** SONUÇ_YAZ (`results/summary.md`'deki "Maliyet" bölümü)

**Aylık projeksiyon:** Gün içinde yalnızca birkaç saat yoğun trafik alan bir servis için:

| Senaryo | Düğüm-saat/ay | Aylık maliyet |
|---|---|---|
| Sabit 4 düğüm (tepeye göre boyutlandırılmış) | 4 × 730 = 2920 | ~195.6 USD |
| Otomatik ölçekleme (günde 4 saat 4 düğüm, kalan 20 saat 1 düğüm) | 4×4×30 + 1×20×30 = 1080 | ~72.4 USD |

Bu senaryoda otomatik ölçekleme düğüm maliyetini yaklaşık **%63** azaltır. Bedeli ise ölçekleme anında kısa süreli yanıt süresi artışıdır (yeni düğümün açılması ~1–2 dk). Bunu azaltmak için `minReplicas` artırılabilir, düşük öncelikli "yer tutucu" (overprovisioning) podlar kullanılabilir veya Spot VM'li ek düğüm havuzu ile maliyet daha da düşürülebilir.

**Deney maliyeti:** SONUÇ_YAZ (Faturalandırma → Raporlar ekran görüntüsü). Tüm deney 1–2 saat sürdüğü için beklenen maliyet 1 USD'nin altındadır.

## 9. Güvenlik ve dayanıklılık

- Konteyner **root olmayan kullanıcıyla** (UID 10001), salt okunur dosya sistemiyle ve ayrıcalık yükseltme kapalı çalışır.
- İmajlar özel Artifact Registry deposunda tutulur; düğümler imajları kendi servis hesabıyla çeker, depoda parola yoktur.
- `readinessProbe` ile hazır olmayan pod'a trafik gönderilmez; `livenessProbe` donan pod'u yeniden başlatır.
- **PodDisruptionBudget** (`minAvailable: 1`) sayesinde Cluster Autoscaler düğüm silerken tüm podları aynı anda kapatamaz.
- `RollingUpdate` (`maxUnavailable: 0`) ile yeni sürüm kesintisiz yayına alınır.

**"Şu bileşen çökerse ne olur?"**

| Bileşen | Sonuç |
|---|---|
| Bir pod | Deployment yenisini başlatır; o sürede trafik diğer podlara gider. |
| Bir düğüm (VM) | Üzerindeki podlar diğer düğümlere taşınır; Cluster Autoscaler gerekirse yeni düğüm açar. |
| metrics-server | HPA yeni karar veremez, mevcut replika sayısı korunur; uygulama çalışmaya devam eder. |
| Kontrol katmanı (zonal küme) | Çalışan podlar trafiğe yanıt vermeye devam eder ama ölçekleme ve dağıtım yapılamaz. Üretimde bölgesel (regional) küme ile çözülür. |
| Kota/maksimum düğüm sınırı | Podlar Pending kalır, yanıt süresi artar; `maxNodes` ve proje kotası yükseltilmelidir. |

## 10. Kaynakların silinmesi

Küme saatlik ücretlendirildiği için **deney biter bitmez** silinmelidir:

```bash
./infra/gke/99-delete-all.sh
```

Betik namespace'i (yük dengeleyiciyle birlikte), kümeyi ve Artifact Registry deposunu siler, ardından açıkta disk/IP/yönlendirme kuralı kalıp kalmadığını listeler.

## 11. Karşılaşılan sorunlar ve çıkarımlar

- HPA'nın yüzde hesaplayabilmesi için Deployment'ta `resources.requests.cpu` tanımlı olmalıdır; yoksa HPA `<unknown>` gösterir.
- Varsayılan scale-down penceresi 5 dakikadır; demoda küçülmeyi göstermek için 120 sn'ye indirildi.
- Cluster Autoscaler pod'un **gerçek CPU kullanımına değil, `requests` değerine** bakarak karar verir; bu yüzden requests değeri gerçekçi seçilmelidir.
- Deneme hesaplarında bölgesel vCPU kotası düşük olabilir (IAM ve Yönetici → Kotalar); `MAX_NODES × 2 vCPU` kotayı aşmamalıdır.
- SONUÇ_YAZ: deney sırasında karşılaşılan ek sorunlar.

## 12. Yapay zekâ kullanım beyanı

Bu projede **Claude (Anthropic)** yapay zekâ asistanı kullanılmıştır:

- Uygulama kodu, Kubernetes manifestleri, kurulum/silme betikleri, k6 senaryosu, ölçüm ve grafik betikleri ile bu README'nin ilk taslağı Claude ile birlikte hazırlanmıştır.
- Bulut hesabının açılması, kümenin kurulması, yük testinin çalıştırılması, ölçüm sonuçlarının yorumlanması, ekran görüntüleri ve demo videosu öğrenci tarafından yapılmıştır.
- Üretilen tüm kod öğrenci tarafından okunmuş, çalıştırılmış ve gerektiğinde değiştirilmiştir.

---

*Öğrenci no: 231118011 – Bulut Bilişim Dersi Projesi*
