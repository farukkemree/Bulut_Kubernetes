# Demo videosu: ekran akışı ve okunacak metin (~9-10 dk)

Hazırlık (kayda başlamadan):
- Chrome'da 2 sekme: **GitHub deposu** ve **Azure portalı (Cloud Shell açık, Bash)**.
- Cloud Shell'de bir kez çalıştır (Claude hazırladıysa gerek yok):
  `cd ~/Bulut_Kubernetes && export PATH=$HOME/bin:$PATH && export BASE_URL=http://68.221.245.116`
- Cloud Shell üst menüsünden **"Yeni oturum"** ile ikinci bir terminal sekmesi aç, onda da aynı satırı çalıştır.
- Ekran kaydı: Windows'ta **Win + Alt + R** (Xbox Game Bar) ya da OBS. Mikrofonun açık olsun.

---

## Sahne 1 – Giriş (0:00–1:00)
**Ekranda:** GitHub deposu, README'nin başı, sonra aşağı kaydırıp mimari diyagram.

> Merhaba, ben Faruk Emre Ök, öğrenci numaram 231118011. Bulut Bilişim dersi kapsamında 7 numaralı proje olan "Yönetilen Kubernetes kümesinde otomatik ölçekleme" projesini anlatacağım.
> Projenin amacı, bir web servisini bulutta yönetilen bir Kubernetes kümesine kurmak ve yük arttıkça sistemin kendiliğinden büyüyüp, yük bitince küçüldüğünü göstermek. Burada iki seviyede ölçekleme var: birincisi Horizontal Pod Autoscaler, yani uygulamanın kopya sayısını artıran HPA; ikincisi Cluster Autoscaler, yani kümeye yeni sanal makine ekleyen bileşen.
> Bulut olarak Microsoft Azure kullandım, çünkü Azure for Students hesabı kredi kartı istemiyor ve Azure Kubernetes Service'in kontrol katmanı ücretsiz.
> Mimari diyagramda görüldüğü gibi: kullanıcı istekleri Azure Load Balancer'dan geçip AKS kümesindeki podlara gidiyor. İmajlar Azure Container Registry'de tutuluyor. Metrikler ve loglar Azure Monitor'e gidiyor. Yükü k6 aracıyla üretiyorum.

## Sahne 2 – Yük testini başlat (1:00–1:45)
**Ekranda:** Cloud Shell, **1. oturum**. Şunu yaz ve Enter'a bas:
```
watch -n 3 'kubectl -n autoscale-demo get hpa; echo; kubectl get nodes; echo; kubectl -n autoscale-demo get pods -o wide'
```
> Şu an kümede 2 düğüm ve 2 pod var. HPA'nın hedefi CPU kullanımının yüzde 50'si, şu an kullanım yüzde 0.

**Ekranda:** **2. oturum**. Şunu yaz ve Enter'a bas:
```
k6 run -e BASE_URL=$BASE_URL loadtest/k6-demo.js
```
> Şimdi k6 ile yaklaşık 6 dakikalık bir yük testi başlatıyorum. Sanal kullanıcı sayısı 10'dan 120'ye kadar çıkacak. Test çalışırken Azure'daki kaynakları ve kodu anlatacağım, sonra ölçeklemeye geri döneceğiz.

## Sahne 3 – Azure portalındaki kaynaklar (1:45–3:00)
**Ekranda:** Azure portalında yeni bir sekme aç → arama çubuğuna "proje7-rg" yaz → kaynak grubunu aç. Sonra "autoscale-aks" kümesine tıkla → soldan **Node pools** (Düğüm havuzları).

> Bu, projenin kaynak grubu. İçinde AKS kümesi, Container Registry, Log Analytics çalışma alanı var.
> Kümenin düğüm havuzunda otomatik ölçekleme açık: en az 1, en fazla 3 düğüm. Düğüm tipi Standard_B2s_v2, yani 2 çekirdek ve 8 GB bellek.
> Burada önemli bir kısıt var: öğrenci aboneliğinde bölge başına toplam 6 çekirdek kotası var. Bu yüzden en fazla 3 düğüm açabiliyorum. Ayrıca öğrenci aboneliği sadece 5 bölgeye izin veriyor. İtalya Kuzey'de bu makine tipine izin verilmediği için kümeyi İspanya Orta bölgesine kurdum.

## Sahne 4 – Kodun açıklaması (3:00–5:30)
**Ekranda:** GitHub sekmesi → `app/main.py`.

> Uygulama Python ve FastAPI ile yazılmış küçük bir REST API. "/work" adresine gelen her istekte n sayısına kadar olan asal sayıları sayıyor. Bunu bilerek saf Python döngüsüyle yazdık ki her istek gerçekten işlemci harcasın ve HPA tetiklensin. Yanıtta isteği hangi podun ve hangi düğümün işlediği de dönüyor; böylece yük dengelemeyi görebiliyoruz.

**Ekranda:** `k8s/deployment.yaml` → `resources` kısmını göster.

> Deployment dosyasında her pod için 250 milicore CPU isteği ve 500 milicore limit var. Bu "requests" değeri çok önemli, çünkü HPA yüzdeyi bu değere göre hesaplıyor, Cluster Autoscaler da yeni düğüm gerekip gerekmediğine bu değere bakarak karar veriyor. Ayrıca readiness ve liveness kontrolleri ile container'ın root olmayan kullanıcıyla çalışması gibi güvenlik ayarları var.

**Ekranda:** `k8s/hpa.yaml`.

> HPA dosyasında en az 2, en fazla 30 pod tanımlı. Hedef ortalama CPU yüzde 50. Büyürken 15 saniyede pod sayısını iki katına çıkarabiliyor. Küçülürken ise 120 saniye bekliyor ki yük kısa süreliğine düştüğünde sistem gereksiz yere açılıp kapanmasın.

**Ekranda:** `infra/aks/01-create-cluster.sh` → `az aks create` satırları.

> Kümeyi bu betikle kurdum. Burada "enable-cluster-autoscaler", min-count 1 ve max-count 3 ile Cluster Autoscaler'ı açıyorum. Küçülmeyi demoda görebilmek için boş düğümün silinme süresini varsayılan 10 dakikadan 3 dakikaya indirdim.

## Sahne 5 – Ölçeklemeyi izle (5:30–7:00)
**Ekranda:** Cloud Shell 1. oturum (watch ekranı).

> Şimdi yük testine dönelim. Gördüğünüz gibi CPU kullanımı yüzde 50'yi geçti ve HPA pod sayısını artırdı. Bazı podlar "Pending" durumunda; yani mevcut düğümlere sığmıyorlar.
> İşte burada Cluster Autoscaler devreye giriyor ve yeni bir sanal makine ekliyor. Düğüm sayısının arttığını görüyoruz. Yeni düğüm hazır olunca bekleyen podlar oraya yerleşiyor.
> Pod eklemek saniyeler sürerken düğüm eklemek yaklaşık 1,5 dakika sürüyor, çünkü önce bir sanal makine açılması ve kümeye katılması gerekiyor.

(Ekranda Pending veya yeni düğüm henüz yoksa: "Birazdan Pending podlar ve yeni düğüm görünecek" de ve 20–30 sn bekle.)

**Ekranda:** 2. oturum, k6 bitince çıkan özet.

> k6 testi bitti. Burada toplam istek sayısı, hata oranı ve yanıt sürelerini görüyoruz.

## Sahne 6 – Ölçüm sonuçları ve maliyet (7:00–9:00)
**Ekranda:** GitHub → README → "7. Sonuçlar" bölümündeki grafik ve tablo.

> Bu grafik, daha önce yaptığım 13 dakikalık asıl deneyin sonucu. En üstte pod sayısı, altında düğüm sayısı, sonra CPU kullanımı ve en altta yanıt süresi var.
> Pod sayısı 2'den 12'ye, düğüm sayısı 1'den 3'e çıktı. HPA aslında 26 pod istedi, ama öğrenci aboneliğinin 6 çekirdek kotası nedeniyle küme 3 düğümde kaldı ve 14 pod beklemede kaldı. Bu, otomatik ölçeklemenin ancak kotanın izin verdiği kadar işe yaradığını gösteriyor.
> Toplam 13.283 istek atıldı, hata oranı yüzde 1'in altında kaldı. Ortanca yanıt süresi 3,4 saniye, yüzde 95'lik dilim 10,8 saniye. En yüksek gecikme, yeni düğüm gelmeden hemen önceki bekleme anında oldu.
> Bir bulgu daha: aşırı yükte podlar sağlık kontrolüne zamanında cevap veremediği için birkaç kez yeniden başladı. Bunu düzeltmek için liveness süresini uzatmak ya da worker sayısını artırmak gerekiyor.

**Ekranda:** README → "8. Maliyet analizi".

> Maliyet açısından: 23 dakikalık deneyde otomatik ölçekleme, sürekli 3 düğüm açık tutmaya göre yaklaşık yüzde 19 tasarruf sağladı. Gün içinde sadece birkaç saat yoğun yük alan bir serviste ise aylık düğüm maliyeti yaklaşık 99 dolardan 43 dolara iniyor, yani yaklaşık yüzde 56 tasarruf.

## Sahne 7 – Kapanış (9:00–9:45)
**Ekranda:** README → "10. Kaynakların silinmesi".

> Küme saatlik ücretlendirildiği için deney bittikten sonra tüm kaynakları bu betikle siliyorum; tek bir kaynak grubunu silmek her şeyi temizliyor.
> Özetle, HPA ve Cluster Autoscaler birlikte çalışarak sistemi yüke göre otomatik büyüttü ve küçülttü; bunun sınırını ise kota ve maksimum düğüm sayısı belirledi. Dinlediğiniz için teşekkürler.

---

**İpuçları**
- Metni okurken acele etme; ekrandaki şeyi gösterip sonra konuş.
- Düğüm sayısı yükselmezse sorun değil: grafikte asıl deneyin sonucu zaten var, onu anlatırsın.
- Video 8–10 dakika olmalı. Kısa kalırsa Sahne 4'te kodu biraz daha ayrıntılı göster.
- Yükleme: YouTube'a "Liste dışı" olarak ya da Google Drive'a yükleyip linki paylaş.
