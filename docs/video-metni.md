# Demo videosu – adım adım rehber

Her adımda şu başlıklar var:
- **🖥️ Açık olacak yer**: hangi sekme, hangi sayfa veya dosya
- **⌨️ Yazacağın komut**: Cloud Shell'e kopyala-yapıştır, sonra Enter (yoksa "—")
- **❓ Ne işe yarar**: komutun ya da sayfanın ne yaptığı (bu kısmı okuma, senin için)
- **👀 Ekranda göreceğin**
- **🎙️ Okuyacağın metin**
- **📘 Kavram**: o adımda ilk kez geçen kelimenin basit anlamı (senin için, okuma)

Kaydı istediğin yerde duraklatabilirsin (⏸ işareti olan yerler duraklatmak için en uygun yerler).
Video toplamda 8–10 dakika olmalı.

---

## 0. Kayıttan önce hazırlık (kayıt KAPALI)

### Hazırlık adımları
1. Chrome'da 2 sekme açık olsun:
   - **Sekme A – GitHub:** https://github.com/farukkemree/Bulut_Kubernetes
   - **Sekme B – Azure:** https://portal.azure.com → üstteki `>_` simgesi → Cloud Shell (Bash) açılır.
2. Cloud Shell'e şunu yapıştır, Enter:
   ```
   cd ~/Bulut_Kubernetes 2>/dev/null || (cd ~ && git clone -q https://github.com/farukkemree/Bulut_Kubernetes.git && cd Bulut_Kubernetes); export PATH=$HOME/bin:$PATH; export BASE_URL=http://68.221.245.116; az aks get-credentials -g proje7-rg -n autoscale-aks --overwrite-existing -o none; which k6 || (mkdir -p ~/bin && curl -sL https://github.com/grafana/k6/releases/download/v2.4.0/k6-v2.4.0-linux-amd64.tar.gz | tar xz -C /tmp && mv /tmp/k6-v2.4.0-linux-amd64/k6 ~/bin/ && which k6)
   ```
   ❓ Proje klasörüne girer, uygulamanın adresini kaydeder, Cloud Shell'i kümeye bağlar, k6 kurulu değilse indirip kurar.
   👀 Ekranda bir yol (/home/faruk/bin/k6) görmelisin. Yol görünmezse bana yaz.
   📘 **Küme (AKS):** Uygulamayı çalıştıran sanal makinelerin hepsi ve onları yöneten Azure servisi. **k6:** Siteye sahte kullanıcı gönderip yük oluşturan program. **Cloud Shell:** Azure'un tarayıcı içindeki komut satırı; bilgisayarına bir şey kurmana gerek yok.
3. Cloud Shell'in üst menüsünde **"Yeni oturum"** düğmesine bas. Yeni sekmede açılan ikinci terminale 2. adımdaki satırı **bir kez daha** yapıştır.
   Artık iki terminalin var: **Terminal 1** (ilk açılan) ve **Terminal 2** (yeni oturum).
4. Kaydı başlat: **Win + Alt + R**. Mikrofonun açık olsun.

---

## 1. Giriş (yaklaşık 1 dk)

**🖥️ Açık olacak yer:** Sekme A (GitHub) – deponun ana sayfası, README'nin en üstü.
**⌨️ Komut:** —
**👀 Ekranda:** Başlık "Yönetilen Kubernetes Kümesinde Otomatik Ölçekleme".

🎙️ *"Merhaba, ben Faruk Emre Ök, öğrenci numaram 231118011. Bulut Bilişim dersi kapsamında 7 numaralı proje olan 'Yönetilen Kubernetes kümesinde otomatik ölçekleme' projesini anlatacağım.*
*Projenin amacı, bir web servisini bulutta yönetilen bir Kubernetes kümesine kurmak ve yük arttığında sistemin kendi kendine büyüyüp, yük bitince küçüldüğünü göstermek.*
*Bulut olarak Microsoft Azure'u, Azure for Students hesabıyla kullandım. Bu hesap kredi kartı istemiyor ve Azure Kubernetes Service'in yönetim katmanı ücretsiz."*

**🖥️ Şimdi:** README'de aşağı kaydır, **"2. Mimari"** başlığındaki diyagramı ekrana getir.

📘 Bu diyagramda geçen kavramlar (okurken aklında olsun):
- **Pod:** Uygulamanın çalışan bir kopyası. Restorandaki bir garson gibi düşün.
- **Düğüm (node):** Podların üzerinde çalıştığı sanal makine. Restoranın bir salonu; her salona belli sayıda garson sığar.
- **Load Balancer:** Gelen istekleri podlara dağıtan kapı. Müşteriyi boş garsona yönlendiren karşılayıcı.
- **HPA:** İşlemci yüzde 50'yi geçince pod (garson) ekleyen kural.
- **Cluster Autoscaler:** Podlar sığmayınca yeni düğüm (salon) açan kural.
- **ACR (Container Registry):** Uygulamanın paketlenmiş hâlinin (Docker imajı) saklandığı depo.
- **Azure Monitor:** Logları ve metrikleri (CPU, bellek vb.) toplayan Azure servisi.

🎙️ *"Mimari diyagramda sistemin parçaları görülüyor. Kullanıcıdan gelen istekler önce Azure Load Balancer'a geliyor. Load Balancer bu istekleri Kubernetes kümesindeki podlara dağıtıyor. Pod, uygulamamın çalışan bir kopyası demek. Podlar da düğüm denen sanal makinelerin üzerinde çalışıyor.*
*Burada iki tane otomatik ölçekleme var. Birincisi HPA: işlemci kullanımı yüzde 50'yi geçince pod sayısını artırıyor. İkincisi Cluster Autoscaler: podlar mevcut makinelere sığmazsa kümeye yeni sanal makine ekliyor.*
*Uygulamanın Docker imajı Azure Container Registry'de duruyor. Loglar ve metrikler Azure Monitor'e gidiyor. Yükü de k6 adlı bir test aracıyla oluşturuyorum."*

⏸ *İstersen burada duraklat.*

---

## 2. Kümenin şu anki hâli ve yük testinin başlatılması (yaklaşık 1 dk)

**🖥️ Açık olacak yer:** Sekme B (Azure) – **Terminal 1**.
**⌨️ Komut (Terminal 1):**
```
watch -n 3 'kubectl -n autoscale-demo get hpa; echo; kubectl get nodes; echo; kubectl -n autoscale-demo get pods -o wide'
```
**❓ Ne işe yarar:** Ekranı her 3 saniyede yeniler ve üç şey gösterir: HPA'nın durumu, düğümler (sanal makineler) ve podlar. Bu ekran açık kaldıkça ölçeklemeyi canlı izleriz. (Çıkmak için Ctrl+C, ama şimdi çıkma.)
📘 **kubectl:** Kubernetes kümesine komut veren program. **watch:** Bir komutu birkaç saniyede bir tekrar çalıştırıp ekranı yenileyen komut. **Running:** Pod çalışıyor ve hazır demek.
**👀 Ekranda göreceğin:**
- En üstte `autoscale-demo ... cpu: 0%/50% ... 2 30 2` → CPU %0, hedef %50, en az 2, en fazla 30 pod, şu an 2 pod.
- Ortada `aks-nodepool1-...` satırları → her satır bir düğüm (sanal makine). Şu an 2 tane.
- Altta `autoscale-demo-...` satırları → her satır bir pod. Şu an 2 tane, hepsi `Running`.

🎙️ *"Bu ekranda kümenin canlı durumunu görüyoruz. En üstte HPA var: şu an işlemci kullanımı yüzde 0, hedefi yüzde 50, en az 2 en fazla 30 pod çalıştırabiliyor. Ortada düğümler, yani sanal makineler var; şu an 2 tane. En altta da podlar var; şu an 2 pod çalışıyor."*

**🖥️ Şimdi:** Cloud Shell'in üstünden **Terminal 2** sekmesine geç.
**⌨️ Komut (Terminal 2):**
```
k6 run -e BASE_URL=$BASE_URL loadtest/k6-demo.js
```
**❓ Ne işe yarar:** k6 aracıyla yaklaşık 6 dakika boyunca siteye sahte kullanıcı gönderir. Kullanıcı sayısı 10'dan 120'ye çıkar, sonra sıfıra iner.
**👀 Ekranda:** `running (0m05s), 010/120 VUs ...` gibi sürekli güncellenen bir satır. VUs = sanal kullanıcı sayısı.
📘 **VU (sanal kullanıcı):** k6'nın taklit ettiği bir kullanıcı; durmadan siteye istek gönderir.

🎙️ *"Şimdi k6 ile yaklaşık 6 dakikalık bir yük testi başlatıyorum. Siteye aynı anda 120'ye kadar sanal kullanıcı istek gönderecek. Test arka planda çalışırken Azure'daki kaynakları ve kodu göstereceğim, sonra ölçeklemenin sonucuna geri döneceğiz."*

---

## 3. Azure portalındaki kaynaklar (yaklaşık 1,5 dk)

**🖥️ Açık olacak yer:** Sekme B (Azure). Cloud Shell panelini kapatma, sadece küçült: Cloud Shell'in sağ üstündeki **"—" (simge durumuna küçült)** düğmesine bas. Portalın üstündeki arama çubuğuna **proje7-rg** yaz ve çıkan **kaynak grubuna** tıkla.
**👀 Ekranda:** Kaynak listesi: `autoscale-aks` (Kubernetes hizmeti), `proje7acr231118011` (Kapsayıcı kayıt defteri), `proje7-logs` (Log Analytics).
📘 **Kaynak grubu:** Bir projenin tüm Azure parçalarını bir arada tutan klasör; silinince içindeki her şey silinir. **Log Analytics:** Logların ve metriklerin saklandığı yer.

🎙️ *"Bu, projenin kaynak grubu. Burada üç ana kaynak var: autoscale-aks adlı Kubernetes kümesi, uygulamanın imajını sakladığım proje7acr adlı Container Registry ve logların toplandığı proje7-logs adlı Log Analytics çalışma alanı."*

**🖥️ Şimdi:** `autoscale-aks`'a tıkla → soldaki menüden **Ayarlar → Düğüm havuzları (Node pools)**.
**👀 Ekranda:** `nodepool1` satırı: düğüm sayısı, boyut `Standard_B2s_v2`, ölçeklendirme yöntemi "Otomatik ölçeklendirme", 1 – 3.
📘 **Düğüm havuzu:** Aynı tipteki sanal makinelerin grubu. **Kota:** Azure'un aboneliğe verdiği üst sınır (burada en fazla 6 işlemci çekirdeği). **Bölge:** Veri merkezinin bulunduğu yer (İspanya, İtalya vb.).

🎙️ *"Kümenin düğüm havuzunda otomatik ölçekleme açık: en az 1, en fazla 3 sanal makine olabiliyor. Makine tipi Standard_B2s_v2, yani 2 işlemci çekirdeği ve 8 GB bellek.*
*Burada önemli bir kısıt var. Öğrenci aboneliğinde bölge başına toplam 6 çekirdek kotası var, bu yüzden en fazla 3 makine açabiliyorum. Ayrıca öğrenci aboneliği sadece 5 bölgeye izin veriyor. İtalya Kuzey bölgesi bu makine tipine izin vermediği için kümeyi İspanya Orta bölgesine kurdum."*

⏸ *İstersen burada duraklat. Yük testi arka planda devam eder.*

---

## 4. Kodun açıklaması (yaklaşık 2,5 dk)

### 4a. Uygulama
**🖥️ Açık olacak yer:** Sekme A (GitHub) → https://github.com/farukkemree/Bulut_Kubernetes/blob/main/app/main.py
**👀 Ekranda:** Python kodu; `count_primes` fonksiyonu ve `@app.get("/work")`.
📘 **FastAPI:** Python ile web servisi yazmaya yarayan kütüphane. **/work:** Sitenin, işlemciyi yoran işi yapan adresi (http://68.221.245.116/work).

🎙️ *"Uygulama Python ve FastAPI ile yazılmış küçük bir web servisi. En önemli kısmı /work adresi. Buraya gelen her istekte, verilen sayıya kadar olan asal sayıları sayıyor. Bunu bilerek yavaş bir Python döngüsüyle yaptık ki her istek gerçekten işlemci harcasın. Böylece yük gelince işlemci kullanımı artıyor ve otomatik ölçekleme tetikleniyor.*
*Yanıtta, isteği hangi podun ve hangi sanal makinenin işlediği de yazıyor. Böylece isteklerin farklı podlara dağıldığını görebiliyoruz."*

### 4b. Deployment (podların tarifi)
**🖥️ Açık olacak yer:** https://github.com/farukkemree/Bulut_Kubernetes/blob/main/k8s/deployment.yaml → `resources:` satırlarını göster.
**❓ Ne işe yarar:** Kubernetes'e "bu uygulamadan kaç pod çalıştır, her pod ne kadar kaynak kullansın" diyen dosya.
📘 **Milicore:** İşlemcinin binde biri; 1000 milicore = 1 çekirdek, 250m = çeyrek çekirdek. **requests:** Podun "bana en az bu kadar ayır" dediği miktar. **limits:** Podun aşamayacağı üst sınır. **Probe:** Podun sağlıklı olup olmadığını düzenli soran kontrol (readiness = istek almaya hazır mı, liveness = hâlâ yaşıyor mu).

🎙️ *"Bu deployment dosyası, Kubernetes'e uygulamayı nasıl çalıştıracağını söylüyor. Burada her pod için 250 milicore işlemci isteği ve 500 milicore sınır var; 1000 milicore bir çekirdek demek. Bu 'requests' değeri çok önemli: HPA yüzdeyi bu değere göre hesaplıyor, Cluster Autoscaler da yeni makine gerekip gerekmediğine bu değere bakarak karar veriyor.*
*Ayrıca readinessProbe ve livenessProbe var. Bunlar podun sağlıklı olup olmadığını kontrol ediyor; cevap vermeyen pod yeniden başlatılıyor. Güvenlik için de uygulama root olmayan bir kullanıcıyla çalışıyor."*

### 4c. HPA (pod ekleme kuralı)
**🖥️ Açık olacak yer:** https://github.com/farukkemree/Bulut_Kubernetes/blob/main/k8s/hpa.yaml
📘 **minReplicas / maxReplicas:** En az ve en fazla pod sayısı. **averageUtilization:** Hedef ortalama işlemci yüzdesi. **Stabilizasyon süresi:** Küçültmeden önce beklenen süre.

🎙️ *"Bu HPA dosyası. minReplicas 2, maxReplicas 30; yani en az 2, en fazla 30 pod. averageUtilization 50; yani podların ortalama işlemci kullanımı yüzde 50'yi geçince pod ekleniyor.*
*Büyürken her 15 saniyede pod sayısını iki katına çıkarabiliyor. Küçülürken ise 120 saniye bekliyor; böylece yük bir anlığına düştüğünde sistem gereksiz yere küçülüp tekrar büyümüyor."*

### 4d. Küme kurulum betiği (makine ekleme kuralı)
**🖥️ Açık olacak yer:** https://github.com/farukkemree/Bulut_Kubernetes/blob/main/infra/aks/01-create-cluster.sh → `az aks create` ile başlayan satırlar.
📘 **Betik (script):** Komutları sırayla çalıştıran dosya. **az:** Azure'u komut satırından yöneten program. **tier free:** AKS yönetim katmanının ücretsiz sürümü; sadece sanal makineler için ödeme yapılır.

🎙️ *"Kümeyi bu betikle kurdum. 'enable-cluster-autoscaler', 'min-count 1' ve 'max-count 3' satırları Cluster Autoscaler'ı açıyor: en az 1, en fazla 3 sanal makine. 'tier free' ile kümenin yönetim katmanı ücretsiz. Küçülmeyi videoda görebilmek için, boşta kalan makinenin silinme süresini varsayılan 10 dakikadan 3 dakikaya indirdim."*

⏸ *İstersen burada duraklat.*

---

## 5. Ölçeklemeyi izleme (yaklaşık 1,5 dk)

**🖥️ Açık olacak yer:** Sekme B (Azure) → aşağıdaki küçültülmüş Cloud Shell'i tekrar aç → **Terminal 1** (watch ekranı).
**⌨️ Komut:** — (ekran zaten kendini yeniliyor)
**👀 Ekranda göreceğin (testin 2–5. dakikaları arası):**
- HPA satırında CPU yüzde 50'nin üstünde (örneğin `cpu: 150%/50%`), REPLICAS sayısı artmış.
- Pod listesinde yeni podlar; bazılarının durumu **`Pending`**.
- Düğüm listesinde **3. satır** belirmiş (yeni sanal makine), önce `NotReady`, sonra `Ready`.
📘 **Pending:** Yer olmadığı için bekleyen pod; salonda yer olmadığı için kapıda bekleyen garson gibi. **NotReady / Ready:** Yeni makine açılıyor / kümeye katıldı ve kullanıma hazır.

🎙️ *"Yük testine geri dönelim. Gördüğünüz gibi işlemci kullanımı yüzde 50'yi geçti ve HPA pod sayısını artırdı. Bazı podlar 'Pending' durumunda; yani mevcut makinelerde yer olmadığı için bekliyorlar.*
*İşte burada Cluster Autoscaler devreye giriyor ve kümeye yeni bir sanal makine ekliyor. Düğüm listesine yeni bir satır geldiğini görüyoruz. Yeni makine hazır olunca bekleyen podlar oraya yerleşiyor.*
*Pod eklemek birkaç saniye sürerken, makine eklemek yaklaşık bir buçuk dakika sürüyor, çünkü önce sanal makinenin açılması ve kümeye katılması gerekiyor."*

> Eğer henüz Pending veya yeni düğüm yoksa: *"Birazdan bekleyen podlar ve yeni makine görünecek"* de, kaydı duraklat, 1 dakika bekle ve tekrar başlat.

**🖥️ Şimdi:** **Terminal 2**'ye geç. k6 bittiyse (en altta `100%` yazar) özet görünür.
**👀 Ekranda:** `http_reqs` (toplam istek), `http_req_failed` (hatalı istek oranı), `http_req_duration` (yanıt süreleri: med = ortanca, p(95) = isteklerin yüzde 95'i bu süreden kısa).
📘 **Ortanca (med):** İsteklerin yarısı bundan hızlı, yarısı yavaş. **p95:** En yavaş yüzde 5 hariç en kötü süre; kullanıcı deneyimini daha iyi gösterir.

🎙️ *"k6 testi bitti. Burada toplam istek sayısını, hata oranını ve yanıt sürelerini görüyoruz. 'med' ortanca yanıt süresi, 'p95' ise isteklerin yüzde 95'inin bu süreden kısa sürdüğünü gösteriyor."*

⏸ *Burada duraklat.*

---

## 6. Asıl deneyin sonuçları ve maliyet (yaklaşık 2 dk)

**🖥️ Açık olacak yer:** Sekme A (GitHub) → README → **"7. Sonuçlar"** başlığı. Grafiğin tamamı ekranda görünsün.
📘 **Kota sınırı:** Abonelik en fazla 6 çekirdeğe izin verdiği için 4. makine açılamadı, fazla podlar Pending kaldı.
**👀 Ekranda:** 4 parçalı grafik (pod sayısı, düğüm sayısı, CPU, yanıt süresi) ve altındaki tablo.

🎙️ *"Bu grafik, daha önce yaptığım 13 dakikalık asıl deneyin sonucu. En üstte pod sayısı, altında düğüm sayısı, sonra işlemci kullanımı ve en altta yanıt süresi var.*
*Pod sayısı 2'den 12'ye, düğüm sayısı 1'den 3'e çıktı. HPA aslında 26 pod istedi, ama öğrenci aboneliğindeki 6 çekirdek kotası yüzünden küme 3 makinede durdu ve 14 pod beklemede kaldı. Bu da otomatik ölçeklemenin ancak kotanın izin verdiği kadar çalışabildiğini gösteriyor.*
*Toplam 13.283 istek gönderildi, hata oranı yüzde 1'in altında kaldı. Ortanca yanıt süresi 3,4 saniye, yüzde 95'lik dilim 10,8 saniye. En yüksek gecikme, yeni makine gelmeden hemen önceki bekleme anında oldu.*
*Bir bulgu daha var: aşırı yükte podlar sağlık kontrolüne zamanında cevap veremediği için birkaç kez yeniden başladı. Bunu düzeltmek için sağlık kontrolünün bekleme süresini uzatmak ya da uygulamadaki işçi sayısını artırmak gerekiyor."*

**🖥️ Şimdi:** README'de **"8. Maliyet analizi"** başlığına kaydır.
📘 **Düğüm-saat:** Bir sanal makinenin bir saat açık kalması; maliyet bununla hesaplanır (B2s_v2 için saatte yaklaşık 0,045 dolar).

🎙️ *"Maliyete bakarsak: 23 dakikalık deneyde otomatik ölçekleme, sürekli 3 makine açık tutmaya göre yaklaşık yüzde 19 tasarruf sağladı. Gün içinde sadece birkaç saat yoğun yük alan gerçek bir serviste ise aylık makine maliyeti yaklaşık 99 dolardan 43 dolara iniyor, yani yaklaşık yüzde 56 tasarruf."*

---

## 7. Kapanış (yaklaşık 30 sn)

**🖥️ Açık olacak yer:** README → **"10. Kaynakların silinmesi"**.

🎙️ *"Küme saatlik ücretlendirildiği için deney bittikten sonra bütün kaynakları bu betikle siliyorum; tek bir kaynak grubunu silmek her şeyi temizliyor.*
*Özetle, HPA ve Cluster Autoscaler birlikte çalışarak sistemi yüke göre otomatik büyüttü ve küçülttü; bunun sınırını da abonelik kotası ve en fazla makine sayısı belirledi. Dinlediğiniz için teşekkür ederim."*

**Kaydı durdur:** Win + Alt + R.

---

## Sonrası
- Videoyu YouTube'a **"Liste dışı"** olarak ya da Google Drive'a yükle ve linki al.
- Bana "**video tamam**" yaz: Azure kaynaklarını silerim, README'yi PDF'e çeviririm.
- Teslim (LMS): GitHub linki + video linki + rapor PDF'i.
