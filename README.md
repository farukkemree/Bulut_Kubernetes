# Yönetilen Kubernetes Kümesinde Otomatik Ölçekleme

**Bulut Bilişim Dersi – Proje 7 (Konteyner ve orkestrasyon)**

Bu depo, bir REST API'nin **Azure Kubernetes Service (AKS)** üzerinde çalıştırılmasını ve yük arttıkça **hem pod sayısının (Horizontal Pod Autoscaler) hem de kümedeki sanal makine sayısının (Cluster Autoscaler)** otomatik artıp yük bitince azalmasını gösterir. Yük k6 ile üretilir; pod/düğüm sayısı, CPU kullanımı ve yanıt süresi ölçülerek grafiklenir ve ölçeklemenin maliyete etkisi analiz edilir.

Bu README aynı zamanda proje raporudur.

**Demo videosu:** https://youtu.be/6hmxJhbHlpY

*Not: Video, anlatımın tamamını koruyabilmek için 1,3 kat hızlandırılmıştır ve süresi 8–10 dakikalık sınırı biraz aşmaktadır. Anlayışınız için teşekkür ederim.*

> Deney 7 Aralık 2026'da Azure for Students aboneliğinde (AKS, spaincentral) yapılmıştır. Ham veriler `results/` klasöründedir: `cluster.csv` (5 sn'de bir pod/düğüm/HPA durumu), `k6.csv.gz` (her isteğin ölçümü), `k6-output.txt` (k6 özeti), `summary.md` ve `autoscaling.png`.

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
    subgraph Yerel["Azure Cloud Shell"]
        K6["k6 yük testi"]
        COL["collect-metrics.sh<br/>(kubectl ile 5 sn'de bir ölçüm)"]
        PLOT["plot_results.py<br/>grafik + maliyet"]
    end

    subgraph AZ["Microsoft Azure – kaynak grubu proje7-rg"]
        ACR["Azure Container Registry<br/>(Basic)"]
        LB["Azure Load Balancer<br/>(Service type=LoadBalancer)"]
        subgraph AKS["AKS kümesi: autoscale-aks (Free tier)"]
            CP["Yönetilen kontrol katmanı<br/>(API server, metrics-server)"]
            HPA["HPA<br/>CPU hedefi %50<br/>2–30 pod"]
            CA["Cluster Autoscaler<br/>1–3 düğüm"]
            subgraph NP["Düğüm havuzu – VM Scale Set (Standard_B2s_v2)"]
                P1["Pod"]
                P2["Pod"]
                P3["Pod ..."]
            end
        end
        MON["Azure Monitor<br/>Container Insights + Log Analytics"]
    end

    GHA["GitHub Actions<br/>docker build + push"] -->|imaj, push token| ACR
    K6 -->|HTTP GET /work| LB --> P1 & P2 & P3
    ACR -->|imaj çekme| NP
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
4. **Cluster Autoscaler** Pending podları görür ve düğüm havuzunun arkasındaki VM Scale Set'e yeni VM ekler (genellikle 2–4 dakika). Podlar yeni düğüme yerleşir.
5. Yük bitince HPA podları azaltır (120 sn stabilizasyon penceresi). Kullanımı %50'nin altında kalan düğümler 3 dakika sonra Cluster Autoscaler tarafından boşaltılıp silinir.

## 3. Kullanılan bulut servisleri ve seçim gerekçeleri

| Servis | Görevi | Neden |
|---|---|---|
| **Azure Kubernetes Service (Free tier)** | Yönetilen Kubernetes kümesi | Kontrol katmanını Microsoft yönetir ve Free tier'da kontrol katmanı ücretsizdir; yalnızca düğüm VM'leri ücretlendirilir. |
| **AKS Cluster Autoscaler** | Düğüm (VM) sayısını 1–3 arasında ayarlar | Projenin istediği altyapı seviyesinde ölçekleme. |
| **Horizontal Pod Autoscaler** | Pod sayısını 2–30 arasında ayarlar | Uygulama seviyesinde ölçekleme. |
| **Azure Container Registry (Basic)** | Docker imajlarının tutulduğu özel kayıt deposu | `--attach-acr` ile AKS'e parolasız (managed identity) bağlanır. |
| **GitHub Actions** | İmajı derleyip ACR'ye gönderir | Azure for Students'ta ACR Tasks (`az acr build`) yasak; bilgisayarda Docker kurmaya da gerek kalmaz. ACR'ye yalnızca push yetkili bir token ile bağlanır. |
| **Azure Load Balancer** | Dışarıdan erişilen genel IP | `Service type: LoadBalancer` ile otomatik oluşur. |
| **Azure Monitor (Container Insights)** | Düğüm/pod CPU, bellek ve sayı grafikleri, loglar | Doküman Azure Monitor'u önerir; konsol ekran görüntüleri buradan alınır. |
| **k6** | Yük testi | Doküman tarafından önerilen araç; aşamalı yük profili tanımlanabilir. |

**Neden Azure?** Proje tanımında AKS ve GKE seçenekleri yer alıyor. **Azure for Students** aboneliği kredi kartı istemeden 100 USD kredi verir ve kredi bitince ücret çekmek yerine aboneliği durdurur; öğrenci için maliyet riski yoktur. AKS'in ücretsiz kontrol katmanı sayesinde kredi yalnızca düğüm VM'leri için harcanır. Google Cloud (GKE) kullanmak isteyenler için `infra/gke/` altında aynı deneyi kuran betikler de bulunur.

**Neden spaincentral, Standard_B2s_v2 ve en fazla 3 düğüm?** Azure for Students aboneliğindeki "Allowed resource deployment regions" politikası yalnızca switzerlandnorth, spaincentral, polandcentral, belgiumcentral ve italynorth bölgelerine izin verir (westeurope yasaktır). Kota bölge başına toplam 6 vCPU; BS ailesi (B2s) için 4, Bsv2 ailesi için 10 vCPU'dur. B2s ile en fazla 2 düğüm açılabilirken B2s_v2 (2 vCPU, 8 GB) ile 3 düğüm = 6 vCPU kotaya tam sığar. Ayrıca AKS her bölgede farklı VM boyutlarına izin veriyor: ilk denenen italynorth'ta yalnızca kotası 0 olan v7 serisi ve F2 kullanılabiliyordu; spaincentral'da B2s_v2 serbest olduğu için küme **spaincentral**'da kuruldu. Bu sınır, Cluster Autoscaler'ın 1 → 2 → 3 düğüme çıkışını göstermek için yeterlidir.

**Uygulama:** `app/main.py` içindeki FastAPI servisi `/work?n=1000000` isteğinde n'ye kadar asal sayıları saf Python döngüsüyle sayar. Bilerek CPU yoğun yazılmıştır, böylece her istek ölçülebilir CPU tüketir ve HPA tetiklenir. Yanıtta isteği işleyen pod ve düğüm adı döner; yük dengelemenin farklı podlara dağıldığı buradan görülebilir.

## 4. Depo yapısı

```
├── app/                    FastAPI uygulaması ve birim testleri
├── Dockerfile              Root olmayan kullanıcıyla çalışan imaj
├── k8s/                    namespace, deployment, service, hpa, pdb
├── infra/aks/              Azure: kontrol, kurulum, dağıtım, bütçe uyarısı ve silme betikleri
├── infra/gke/              Google Cloud alternatifi
├── loadtest/               k6 yük testi senaryoları
├── monitoring/             Ölçüm toplama ve grafik/maliyet betikleri
├── results/                Deney çıktıları (grafikler, özet)
├── docs/                   Konsol ekran görüntüleri
└── .github/workflows/ci.yml  Test + Docker derleme + manifest doğrulama
```

## 5. Kurulum

### 5.1 Ön koşullar

- **Azure for Students** aboneliği ([azure.microsoft.com/free/students](https://azure.microsoft.com/free/students/)), üniversite e-postasıyla, kredi kartı gerekmez.
- **Azure Cloud Shell (Bash)** kullanmak en kolayıdır: portalın üstündeki `>_` simgesi. `az`, `kubectl`, `git` ve `python3` hazır gelir. k6 kurulumu (sudo gerekmez):
  ```bash
  K6V=$(curl -s https://api.github.com/repos/grafana/k6/releases/latest | grep -oP '"tag_name": "\K[^"]+')
  curl -sL https://github.com/grafana/k6/releases/download/$K6V/k6-$K6V-linux-amd64.tar.gz | tar xz
  mkdir -p ~/bin && mv k6-$K6V-linux-amd64/k6 ~/bin/ && export PATH=$HOME/bin:$PATH && k6 version
  ```

### 5.2 Ön kontrol ve bütçe uyarısı

```bash
git clone <bu-depo> && cd <bu-depo>
./infra/aks/00-check.sh                     # sağlayıcıları kaydeder, vCPU kotasını ve izinli bölgeleri gösterir
./infra/aks/budget-alert.sh <e-posta>       # 20 USD aylık bütçe, %50/%90 e-posta uyarısı
```

Bölge kısıtlaması hatası (`RequestDisallowedByAzure`) alınırsa `export LOCATION=<izinli-bölge>` ile başka bölge seçilir.

### 5.3 Kümeyi kur ve uygulamayı dağıt

```bash
export ACR=proje7acr<benzersiz-ek>          # küresel benzersiz, küçük harf + rakam
./infra/aks/01-create-cluster.sh            # ~5-10 dk: kaynak grubu + ACR + AKS (1-3 düğüm autoscaler)
gh auth login                               # Cloud Shell'de bir kez, GitHub'a giriş
export GH_REPO=<kullanici>/Bulut_Kubernetes
./infra/aks/01b-github-acr-token.sh         # ACR push token'ını GitHub secret'larına yazar
gh workflow run build-push-acr.yml -R $GH_REPO && sleep 10 && gh run watch -R $GH_REPO
# GitHub Actions kullanılamıyorsa imajı kümenin içinde Kaniko ile derle:
# ./infra/aks/01c-build-in-cluster.sh
./infra/aks/02-build-and-deploy.sh          # kubectl apply, sonunda dış IP'yi yazar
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

Cloud Shell'de üç oturum açılır (üstteki "Yeni oturum aç" düğmesi):

```bash
# Oturum 1 – küme durumunu 5 sn'de bir kaydet
./monitoring/collect-metrics.sh results/cluster.csv

# Oturum 2 – canlı izleme (videoda gösterilecek)
watch -n 2 'kubectl -n autoscale-demo get hpa; echo; kubectl get nodes; echo; kubectl -n autoscale-demo get pods -o wide | head -40'

# Oturum 3 – yük testi (~13 dk)
k6 run -e BASE_URL=$BASE_URL --out csv=results/k6.csv loadtest/k6-autoscale.js
```

k6 bittikten sonra düğümlerin azaldığını görmek için Oturum 1 **10 dakika daha** açık bırakılır, sonra `Ctrl+C` ile durdurulur. Ardından:

```bash
pip install --user -r monitoring/requirements.txt
python3 monitoring/plot_results.py --cluster results/cluster.csv --k6 results/k6.csv \
  --node-price 0.045 --max-nodes 3 --out results/
```

**Yük profili (`loadtest/k6-autoscale.js`):**

| Aşama | Süre | Sanal kullanıcı | Beklenen davranış |
|---|---|---|---|
| Isınma | 1 dk | 0 → 10 | 2 pod yeterli |
| Artış | 2 dk | 10 → 50 | HPA pod ekler |
| Yoğun yük | 3 dk | 50 → 120 | Podlar sığmaz → Pending → yeni düğüm |
| Tepe | 5 dk | 120 | Sistem dengeye oturur |
| Düşüş | 2 dk | 120 → 0 | Pod sayısı azalır |
| (izleme) | ~10 dk | 0 | Boş düğümler silinir |

**Konfigürasyon özeti:**

| Parametre | Değer |
|---|---|
| Pod kaynak isteği / limiti | 250m CPU, 256Mi / 500m CPU, 256Mi |
| HPA hedefi | Ortalama CPU %50, min 2 / max 30 pod |
| HPA scale-up | 15 sn'de %100 veya 4 pod (hangisi büyükse) |
| HPA scale-down | 120 sn stabilizasyon, 30 sn'de en fazla %50 azaltma |
| Düğüm tipi | Standard_B2s_v2 (2 vCPU, 8 GB) |
| Cluster Autoscaler | min 1 / max 3 düğüm, scan-interval 10 sn, scale-down-unneeded-time 3 dk |
| Bölge | spaincentral (öğrenci politikasının izin verdiği bölgelerden) |

## 7. Sonuçlar

![Otomatik ölçekleme grafiği](results/autoscaling.png)

*Şekil 1 – Üstten alta: hazır/hedef/bekleyen pod sayısı, düğüm sayısı, ortalama CPU, yanıt süresi (p50/p95) ve istek hızı. k6 testi 0,5. dakikada başlayıp 13,5. dakikada bitti; sonraki 10 dakika ölçek küçültme izlendi.*

| Ölçüm | Değer |
|---|---|
| Pod sayısı (hazır, min → max) | 2 → 12 (HPA'nın istediği en yüksek değer 26) |
| Düğüm sayısı (min → max) | 1 → 3 (kotanın izin verdiği üst sınır) |
| Yük başlangıcından ilk pod artışına kadar geçen süre | ~1,6 dk (CPU %50'yi geçtiği an, 2,1. dk) |
| İlk Pending pod'dan yeni düğümün Ready olmasına kadar geçen süre | 1. yeni düğüm: ~1,4 dk (2,1 → 3,5. dk), 2. yeni düğüm: ~1,5 dk (5,1 → 6,6. dk) |
| Yük bitiminden pod sayısının min'e (2) dönmesine kadar | ~4,9 dk (13,5 → 18,4. dk) |
| Yük bitiminden düğüm sayısının azalmasına kadar | 3 → 2 düğüm: ~7 dk (20,6. dk). 2 → 1 düğüme inilmedi (aşağıya bakınız) |
| Toplam istek / hata oranı | 13 283 istek (ortalama 17 istek/sn, tepe ~27 istek/sn) / %0,96 |
| Yanıt süresi p50 / p95 / p99 | 3 447 ms / 10 811 ms / 14 289 ms |
| Ölçekleme sırasındaki en yüksek p95 (10 sn'lik dilim) | 24 328 ms (3,6. dk, ilk yeni düğüm gelmeden hemen önce) |
| Tek istek, yüksüz | ~130–140 ms |

**Yorum**

1. **HPA hızlı tepki verdi.** Ortalama CPU %50 eşiğini geçtikten sonraki ilk ölçümde (15 sn içinde) hedef replika 2'den 6'ya çıktı. Yük arttıkça hedef 7 → 14 → 22 → 26'ya yükseldi.
2. **Cluster Autoscaler, Pending podları görünce düğüm ekledi.** Bir podun Pending olmasından yeni VM'nin Ready olmasına kadar ~1,5 dakika geçti. Bu, pod eklemeye (saniyeler) göre çok daha yavaştır, çünkü önce bir VM açılması, Kubernetes'e katılması ve imajın çekilmesi gerekir. Grafikteki en yüksek gecikme (p95 ≈ 24 sn) tam da bu bekleme anına denk gelir. İkinci düğüm gelince gecikme belirgin biçimde düşmüştür.
3. **Kapasite kotaya takıldı.** HPA 26 pod istedi, ancak öğrenci aboneliğinin 6 vCPU kotası nedeniyle küme en fazla 3 düğüme (≈ 12 pod) büyüyebildi. Testin geri kalanında 14 pod sürekli Pending kaldı, CPU kullanımı %100–150 aralığında seyretti ve p95 yanıt süresi 8–12 sn bandında kaldı. Bu, otomatik ölçeklemenin **ancak üst sınırlar (maxNodes, abonelik kotası) izin verdiği kadar** işe yaradığını gösteriyor. Gerçek bir sistemde bu yük için ya kota artırılmalı ya da kod hızlandırılmalıdır.
4. **Aşırı yükte podlar yeniden başladı.** Her uygulama podu test sırasında 3 kez yeniden başladı (`RESTARTS 3`). Tek worker'lı uvicorn süreci CPU limitine (500m) dayandığında `/healthz` isteğine 1 sn içinde yanıt veremedi, `livenessProbe` başarısız sayıldı ve kubelet podu yeniden başlattı. Grafikteki "hazır pod" çizgisinin 2.–4. dakikalar arasında 1'e düşmesi bunun sonucudur. Çözüm: liveness için daha uzun `timeoutSeconds`/`failureThreshold`, ayrı bir sağlık kontrolü thread'i veya worker sayısını artırmak.
5. **Ölçek küçültme bilinçli olarak yavaş.** Yük bitince HPA 120 sn'lik stabilizasyon penceresi dolana kadar bekledi, sonra 30 sn'de bir yarıya indirerek ~5 dakikada 2 poda döndü. Cluster Autoscaler ise boş kalan düğümü 3 dakikalık `scale-down-unneeded-time` sonrasında boşaltıp sildi (3 → 2). Bu yavaşlık, yükün kısa süreli düşüp tekrar arttığı durumlarda gereksiz açma-kapamayı (flapping) önler.
6. **Neden 1 düğüme inmedi?** Cluster Autoscaler durumu `scaleDown: NoCandidates` gösterdi. Kalan iki düğümün her biri, `requests` toplamına göre %50 kullanım eşiğinin üzerinde: 2 uygulama podu (2 × 250m) + metrics-server, konnectivity-agent, Azure Monitor ajanı gibi sistem podları. Yani `minReplicas: 2` ve sistem podlarıyla birlikte kümenin dengeli hâli 2 düğümdür. 1 düğüme inmek için `minReplicas: 1` yapılabilir veya `scale-down-utilization-threshold` yükseltilebilir. Not: Sonraki günlerde sistem podlarının yerleşimi değişince Cluster Autoscaler kümeyi 1 düğüme indirmiştir (Şekil 3).

**Konsol ekran görüntüleri** (Azure portalı, 10 Aralık 2026):

![proje7-rg kaynak grubu](docs/01-kaynak-grubu.png)
*Şekil 2 – proje7-rg kaynak grubu: AKS kümesi (Spain Central), Container Registry, Log Analytics çalışma alanı ve Container Insights veri toplama kuralı.*

![Düğüm havuzları](docs/02-dugum-havuzlari.png)
*Şekil 3 – autoscale-aks → Düğüm havuzları: nodepool1 otomatik ölçeklendirme modunda. Yük olmadığı için düğüm sayısı alt sınır olan 1'e inmiş durumda.*

![İş yükleri](docs/03-is-yukleri.png)
*Şekil 4 – autoscale-aks → İş yükleri: autoscale-demo dağıtımı yük yokken HPA alt sınırı olan 2/2 podla çalışıyor. Diğerleri kube-system sistem bileşenleri.*

![Maliyet analizi](docs/04-maliyet-analizi.png)
*Şekil 5 – Cost Management → Maliyet analizi, Aralık 2026, kaynak grubu proje7-rg filtresi.*

## 8. Maliyet analizi

Ölçeklemenin maliyete etkisi, `plot_results.py` tarafından şu şekilde hesaplanır:

- **Otomatik ölçekleme maliyeti** = Σ (her ölçüm aralığındaki düğüm sayısı × aralık süresi) × düğüm saatlik fiyatı
- **Sabit kapasite maliyeti** = tepe yük için gereken düğüm sayısı (3) × toplam süre × saatlik fiyat

Fiyat varsayımları (Spain Central, isteğe bağlı fiyatlandırma; deney tarihinde [Azure fiyat hesaplayıcısından](https://azure.microsoft.com/pricing/calculator/) kontrol edilmeli):

| Kalem | Yaklaşık fiyat |
|---|---|
| Standard_B2s_v2 Linux VM (düğüm) | ~0.045 USD/saat |
| AKS kontrol katmanı (Free tier) | 0 |
| ACR Basic | ~0.167 USD/gün |
| Standard Load Balancer + genel IP | ~0.03 USD/saat |
| 30 GB OS diski (düğüm başına) | ~1.5 USD/ay |
| Log Analytics veri alımı | GB başına ücretli, kısa deneyde birkaç kuruş |

**Deney sonucu (23,5 dakikalık ölçüm penceresi):**

| | Düğüm-saat | Düğüm maliyeti |
|---|---|---|
| Otomatik ölçekleme (gerçekleşen) | 0,96 | 0,043 USD |
| Sürekli 3 düğüm açık olsaydı | 1,17 | 0,053 USD |
| Fark | | %18,6 tasarruf |

Bu kısa deneyde tasarruf %18,6'da kaldı, çünkü 23,5 dakikanın 13 dakikası yoğun yüktü ve küme bu sürenin çoğunda zaten tepe kapasitede (3 düğüm) çalıştı. Tasarruf, yükün zamanın küçük bir kısmında yoğun olduğu gerçek kullanımda büyür (aşağıdaki aylık projeksiyon). Deneyin sonunda küme 2 düğümde dengelendiği için gerçek boşta maliyeti 1 düğüm yerine 2 düğümdür.

**Aylık projeksiyon:** Gün içinde yalnızca birkaç saat yoğun trafik alan bir servis için:

| Senaryo | Düğüm-saat/ay | Aylık düğüm maliyeti |
|---|---|---|
| Sabit 3 düğüm (tepeye göre boyutlandırılmış) | 3 × 730 = 2190 | ~98.6 USD |
| Otomatik ölçekleme (günde 4 saat 3 düğüm, kalan 20 saat 1 düğüm) | 3×4×30 + 1×20×30 = 960 | ~43.2 USD |

Bu senaryoda otomatik ölçekleme düğüm maliyetini yaklaşık **%56** azaltır. Bedeli ise ölçekleme anında kısa süreli yanıt süresi artışıdır (yeni düğümün açılması birkaç dakika). Bunu azaltmak için `minReplicas` artırılabilir, düşük öncelikli "yer tutucu" (overprovisioning) podlar kullanılabilir; maliyeti daha da düşürmek için Spot VM'li ek düğüm havuzu eklenebilir.

**Gerçekleşen maliyet:** Cost Management ekranında (Şekil 5) proje7-rg kaynak grubu için Aralık 2026 toplamı **0,52 USD** görünür (Container Registry 0,52 USD, Log Analytics 0,00 USD). Bu filtreye AKS düğümleri (VM Scale Set), diskleri ve yük dengeleyici dahil değildir, çünkü AKS bunları otomatik oluşturduğu ayrı düğüm kaynak grubunda (`MC_proje7-rg_autoscale-aks_spaincentral`) faturalandırır. Küme deney ve demo videosu için yaklaşık 3,5 gün açık kaldı (çoğunlukla 1–2 düğüm). Düğüm fiyatına göre bu kısmın tahmini maliyeti birkaç USD'dir. Tüm tutar Azure for Students kredisinden düşer, karttan ücret alınmaz. Kaynak grubu silindiğinde düğüm kaynak grubu da otomatik silinir.

## 9. Güvenlik ve dayanıklılık

- Konteyner **root olmayan kullanıcıyla** (UID 10001), salt okunur dosya sistemiyle ve ayrıcalık yükseltme kapalı çalışır.
- İmajlar özel ACR'de tutulur; AKS imajları **managed identity** ile çeker, depoda veya kodda parola yoktur.
- `readinessProbe` ile hazır olmayan pod'a trafik gönderilmez; `livenessProbe` donan pod'u yeniden başlatır.
- **PodDisruptionBudget** (`minAvailable: 1`) sayesinde Cluster Autoscaler düğüm silerken tüm podları aynı anda kapatamaz.
- `RollingUpdate` (`maxUnavailable: 0`) ile yeni sürüm kesintisiz yayına alınır.

**"Şu bileşen çökerse ne olur?"**

| Bileşen | Sonuç |
|---|---|
| Bir pod | Deployment yenisini başlatır; o sürede trafik diğer podlara gider. |
| Bir düğüm (VM) | Üzerindeki podlar diğer düğümlere taşınır; Cluster Autoscaler gerekirse yeni düğüm açar. |
| metrics-server | HPA yeni karar veremez, mevcut replika sayısı korunur; uygulama çalışmaya devam eder. |
| Kontrol katmanı | Çalışan podlar trafiğe yanıt vermeye devam eder ama ölçekleme ve dağıtım yapılamaz. Free tier'da SLA yoktur; üretimde Standard tier kullanılır. |
| vCPU kotası / maksimum düğüm sınırı | Podlar Pending kalır, yanıt süresi artar; `MAX_NODES` ve abonelik kotası yükseltilmelidir. |

## 10. Kaynakların silinmesi

Düğümler saatlik ücretlendirildiği için **deney biter bitmez** silinmelidir:

```bash
./infra/aks/99-delete-all.sh
```

Betik `proje7-rg` kaynak grubunu (küme, ACR, Log Analytics çalışma alanı, IP, diskler) siler; AKS'nin oluşturduğu `MC_*` düğüm grubu da onunla birlikte silinir.

## 11. Karşılaşılan sorunlar ve çıkarımlar

- HPA'nın yüzde hesaplayabilmesi için Deployment'ta `resources.requests.cpu` tanımlı olmalıdır; yoksa HPA `<unknown>` gösterir.
- Varsayılan HPA scale-down penceresi 5 dk, Cluster Autoscaler'ın boş düğüm bekleme süresi 10 dk'dır; demoda küçülmeyi göstermek için sırasıyla 120 sn ve 3 dk'ya indirildi.
- Cluster Autoscaler pod'un **gerçek CPU kullanımına değil, `requests` değerine** bakarak karar verir; bu yüzden requests değeri gerçekçi seçilmelidir.
- Öğrenci aboneliklerinde bölge ve VM boyutu politikaları ile düşük vCPU kotası vardır; `00-check.sh` bunları kurulumdan önce gösterir.
- İkinci denemede `The VM size of Standard_B2s_v2 is not allowed in your subscription in location 'italynorth'` hatası alındı. Geçersiz bir VM boyutuyla `az aks create` çalıştırıldığında Azure izinli boyutları hata mesajında listeliyor; bu yöntemle diğer izinli bölgeler tarandı ve spaincentral seçildi (`00-check.sh` bu taramayı otomatik yapar).
- `az acr build` çalıştırıldığında `TasksOperationsNotAllowed` hatası alındı: öğrenci aboneliklerinde ACR Tasks kapalı. İmaj derleme GitHub Actions'a taşındı; ACR'ye yalnızca push yetkili, kapsamı sınırlı bir ACR token'ı ile bağlanılıyor.
- GitHub Actions iş akışı "account is locked due to a billing issue" nedeniyle başlamadı. Yedek olarak imaj, AKS kümesinin içinde çalışan bir **Kaniko** pod'u ile derlenip ACR'ye gönderildi (`01c-build-in-cluster.sh`); kaynak kod pod'a tar olarak stdin'den aktarılır, Docker daemon gerekmez.
- İlk `az aks create` denemesi `RequestDisallowedByAzure` hatasıyla başarısız oldu: Container Insights eklentisi varsayılan Log Analytics çalışma alanını East US bölgesinde açmaya çalıştı ve bölge politikası buna izin vermedi. Çözüm olarak çalışma alanı izinli bir bölgede elle oluşturulup `--workspace-resource-id` ile kümeye verildi.
- Yük altında liveness probe başarısızlıkları nedeniyle podlar yeniden başladı (bkz. 7. bölüm, 4. madde).
- Küme 2 düğümün altına inmedi; bunun nedeni `minReplicas` ve sistem podlarının `requests` toplamıdır (bkz. 7. bölüm, 6. madde).

## 12. Yapay zekâ kullanım beyanı

Bu projede **Claude (Anthropic)** yapay zekâ asistanı bir yardımcı olarak kullanılmıştır. İş bölümü şöyledir:

**Öğrencinin yaptıkları**
- Ders dokümanındaki proje gereksinimlerinin belirlenmesi ve bulut sağlayıcısı olarak Azure for Students'ın seçilmesi,
- Azure for Students aboneliğinin ve GitHub deposunun oluşturulması, erişim izinlerinin (GitHub girişi, ACR erişim anahtarı) onaylanması,
- Kurulum sırasında çıkan engellerde (bölge kısıtlaması, VM boyutu, ACR Tasks yasağı, GitHub Actions kilidi) hangi çözümle ilerleneceğine karar verilmesi,
- Kaynakların ne zaman açık tutulup ne zaman silineceğine karar verilmesi ve maliyetin takibi,
- Üretilen kodun, Kubernetes manifestlerinin ve raporun incelenmesi, ölçüm sonuçlarının yorumlanması,
- Konsol ekran görüntüleri ve kendi sesiyle anlatılan demo videosu.

**Yapay zekâ yardımıyla hazırlananlar**
- Uygulama kodu, kurulum/silme betikleri, k6 senaryosu, ölçüm ve grafik betiklerinin ilk sürümleri,
- Azure Cloud Shell'de kurulum komutlarının çalıştırılması ve hata ayıklama,
- Bu README raporunun taslağı.

Kubernetes manifestleri, Dockerfile,tüm kod ve rapor öğrenci tarafından okunmuş ve anlaşılmıştır; demo videosunda ve görüşmede kodun açıklaması öğrenci tarafından yapılmaktadır.

---

*Öğrenci no: 231118011 – Bulut Bilişim Dersi Projesi*
