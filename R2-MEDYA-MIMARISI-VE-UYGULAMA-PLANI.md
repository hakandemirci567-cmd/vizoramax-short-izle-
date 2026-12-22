# VizoraMax Short — Cloudflare R2 düşük maliyetli medya mimarisi

**Karar durumu:** Geliştirme dalında mimari taslak. Cloudflare hesabı/bucket oluşturulmadı, Supabase şeması değiştirilmedi, hiçbir servise deploy yapılmadı.

## 1. Hedef ve bütçe

- Başlangıç hedefi: aylık 0 USD mümkünse; mutlak kullanıcı bütçe sınırı 10 USD/ay.
- Ücretsiz kotayı aşan kullanımda otomatik olarak ücretli plana geçiş veya harcama yapılmayacak; önce kullanıcı onayı alınacak.
- R2 Standard ücretsiz kotası: ayda 10 GB-month depolama, 1 milyon Class A ve 10 milyon Class B işlem. İnternet egress ücreti yoktur.
- Workers Free: günlük 100.000 istek; her çağrıda 10 ms CPU süresi. Bu limitler sınırsız video proxy'si veya video dönüştürme kapasitesi olarak yorumlanmamalıdır.
- Cloudflare fiyat sayfaları: https://developers.cloudflare.com/r2/pricing/ ve https://developers.cloudflare.com/workers/platform/pricing/

## 2. Mimari kararı

- Supabase mevcut kimlik doğrulama, katalog, bölümler, içerik üreticisi hesapları ve yayın onayı için korunur.
- Cloudflare R2 Standard özel bucket, kaynak video ve HLS çıktılarının nesne deposu olarak değerlendirilir.
- Cloudflare Worker yalnızca kısa yetkili erişim/manifest kontrolü ve gerekiyorsa küçük metadata işlemleri için kullanılır. Büyük video dosyalarını Worker üzerinden belleğe alıp dönüştürmez.
- FFmpeg HLS paketlemesi ilk aşamada geliştirme/test bilgisayarında çalıştırılır. Üretim otomasyonu için ayrı bir işlem sunucusu gerekir; bu sunucu ücretsiz varsayılmayacaktır.
- Video segmentleri ve manifestler özel bucket'ta tutulur. İzleyiciye doğrudan kalıcı herkese açık nesne URL'si verilmez.
- R2 S3-compatible API için erişim anahtarı yalnızca sunucu tarafı secret olarak saklanır. Tarayıcıya R2 secret/access key gönderilmez.

## 3. Güvenli akış

1. İçerik üreticisi Supabase Auth ile doğrulanmış oturum açar.
2. Supabase Edge Function kullanıcıyı, aktif içerik üreticisi hesabını, dizi/bölüm sahipliğini ve taslak durumunu kontrol eder.
3. Function, R2'ye doğrudan yükleme için kısıtlı ve kısa ömürlü presigned upload URL üretir. Yükleme istemciden R2'ye doğrudan gider; video gövdesi Edge Function/Worker üzerinden geçirilmez.
4. Yükleme tamamlanınca sunucu nesne boyutunu ve metadata'yı kontrol eder. Bu kontrol tek başına antivirüs veya codec doğrulaması sayılmaz.
5. FFmpeg, kaynağı doğrulayarak HLS manifesti ve segmentleri üretir. İşlem sonucu ve kalite kontrolü tamamlanmadan bölüm yayınlanabilir duruma geçmez.
6. İşlenmiş HLS nesneleri özel R2 bucket'a yüklenir.
7. Yönetici lisans/hak, görüntü kalitesi, dikey format ve içerik kontrolünü tamamlayıp yayına onay verir.
8. Oynatma isteğinde sunucu oturum ve yayın durumunu kontrol eder. HLS manifesti/segment erişimi kısa ömürlü, imzalı veya Worker tarafından yetkilendirilmiş olmalıdır.
9. İzleme ve hata ölçümleri Supabase'e olay olarak kaydedilir; video segmentlerinin her isteğinde gereksiz veritabanı sorgusu yapılmaz.

## 4. Kritik teknik sınırlamalar

- R2 egress ücretsiz olsa da depolama ve işlem kotası sınırsız değildir.
- R2 tek başına HLS kodlama/transcoding yapmaz.
- Workers Free 10 ms CPU süresi video dönüştürme için uygun değildir.
- HLS'de bir bölüm onlarca/yüzlerce segment isteği oluşturabilir; Worker üzerinden yetkilendirme yapılacaksa günlük istek kotası gerçek trafikle modellenmelidir.
- Presigned S3 URL, R2 S3 API endpoint'i içindir; özel custom domain/CDN dağıtımı ve token doğrulama tasarımı ayrıca test edilmelidir. URL'yi yalnızca host değiştirerek custom domain'e çevirmek güvenli veya desteklenen bir yöntem varsayılmayacaktır.
- Supabase Edge Functions'ın ücretsiz kota/uyku/çalışma limitleri ve R2 entegrasyonu üretim yükünden önce doğrulanmalıdır.
- İlk sürümde DRM vaat edilmez. İmzalı URL ve erişim kontrolü indirmeyi zorlaştırır; ekran kaydını tamamen engellemez.

## 5. Önce yapılacak güvenli işler

1. R2 ve Workers güncel dokümantasyonunu doğrula.
2. Supabase migration geçmişini salt okunur inceleyip mevcut upload ledger ile yeni provider metadata'sının uyumunu tasarla.
3. Yalnızca geliştirme dalında R2 upload/manifest erişim sözleşmesini ve FFmpeg paketleme betiğini hazırla.
4. Yerel örnek video ile HLS üretimini test et; süre, çözünürlük, en-boy oranı, segment sayısı ve dosya boyutunu raporla.
5. R2 hesabı/bucket ve secret yapılandırması için kullanıcıyı adım adım yönlendir; anahtarları sohbet veya GitHub'a yazma.
6. Entegrasyon testleri geçmeden Edge Function/Worker deploy etme.
7. Gerçek yükleme ve oynatma testi tamamlanmadan canlıya geçme.

## 6. Değiştirilmeyecek güvenlik sınırları

- `main` dalı değiştirilmeyecek.
- PR #5 birleştirilmeyecek.
- Supabase production migration uygulanmayacak.
- Supabase Edge Function deploy edilmeyecek.
- Cloudflare Worker deploy edilmeyecek.
- Kullanıcının açık onayı olmadan ücretli plan, bakiye yükleme veya ücretli kaynak etkinleştirilmeyecek.
