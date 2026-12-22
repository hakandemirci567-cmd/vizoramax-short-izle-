# VizoraMax Short — Video Altyapısı Kararı ve Uygulama Planı

**Durum:** Tasarım kararı önerisi; henüz sağlayıcı hesabı bağlanmadı, kod deploy edilmedi ve veritabanı değiştirilmedi.

## 1. Mevcut durumun doğrulanmış fotoğrafı

- İçerik Stüdyosu, Supabase Storage için imzalı yükleme bileti ve TUS yükleme akışına sahip.
- Supabase Storage'daki kaynak videoyu doğrulayan `complete-media-upload` işlevi yalnızca dosya boyutu, MIME bilgisi ve dosya imzasını kontrol ediyor. Bu antivirüs taraması veya video dönüştürme değildir.
- `get-playback-url` yalnızca `series-source` içindeki ham dosya için 10 dakikalık imzalı URL üretir.
- Supabase projesinde şu anda deploy edilmiş Edge Function yok.
- Bölümün `published` olması ve tamamlanmış yükleme kaydına sahip olması oynatma için gerekli; ancak HLS/ABR dönüştürme ve işlem tamamlanma sinyali yok.
- `episodes` ve `media_upload_requests` tablolarında harici video sağlayıcısına ait video kimliği veya transcode durumu alanları henüz bulunmuyor.
- Bu nedenle mevcut sistem gerçek bir üretim video hattı olarak kabul edilemez.

## 2. Önerilen sağlayıcı: Bunny Stream

İlk sürüm için Bunny Stream önerilir. Nedenleri:

- Standart video kodlama/transcoding ek ücret olmadan sunuluyor.
- HLS uyarlamalı akış üretiyor; izleyicinin bağlantısına göre kalite değiştirebiliyor.
- Tarayıcı ve mobil cihazlardan TUS ile devam ettirilebilir yükleme destekliyor.
- İmzalı, süreli oynatma erişimi ve alan adı kısıtlamaları bulunuyor.
- Webhook ile yükleme/kodlama durumları bildirilebiliyor.
- MediaCage Basic DRM ve mobil SDK seçenekleri var; bunlar içerik korumasını artırır ancak ekran kaydını tamamen engelleme garantisi olarak sunulmamalı.

Resmî belgeler:
- Genel bakış: https://bunny.net/docs/stream/index
- Tarayıcıdan TUS yükleme ve imza üretimi: https://bunny.net/docs/stream/upload/laravel
- Güvenli oynatma: https://bunny.net/docs/stream/security
- Fiyatlandırma: https://bunny.net/docs/stream/pricing

### Maliyet yaklaşımı

Bunny'nin standart kodlaması ücretsizdir. Resmî fiyat sayfasında depolama Avrupa bölgesi için 0,01 USD/GB; CDN aktarımı standart ağda bölgeye göre, Volume ağında ilk 500 TB için 0,005 USD/GB olarak listelenir. Aylık minimum kullanım 1 USD'dir. Türkiye'deki gerçek trafik hangi CDN bölgesinden servis edildiğine göre farklılaşabilir; ilk yüklemeden önce kontrol edilmelidir.

Karşılaştırma için Cloudflare Stream kodlama ve giriş trafiğini ücretsiz tutar; depolama 1.000 dakika başına aylık 5 USD, izletim ise 1.000 dakika başına 1 USD olarak ücretlendirilir. Mux Basic kalite girişte ücretsizdir ve aylık ilk 100.000 izletim dakikasını ücretsiz sunar; sonraki maliyetler çözünürlük ve dakika üzerinden hesaplanır.

Bunlar sağlayıcıların yayımladığı fiyatlardır; gerçek aylık maliyet izlenen dakika, bitrate, saklanan içerik ve bölgesel trafik ölçülmeden kesinleştirilemez.

## 3. Hedef medya akışı

1. İçerik üreticisi doğrulanmış hesabıyla giriş yapar.
2. Edge Function kullanıcının aktif içerik üreticisi hesabını, dizi/bölüm sahipliğini ve taslak durumunu kontrol eder.
3. Sunucu Bunny API anahtarıyla video kaydı oluşturur ve TUS için süreli imza döndürür.
4. Tarayıcı videoyu doğrudan Bunny'ye TUS ile yükler. Bunny API anahtarı tarayıcıya gönderilmez.
5. Yükleme tamamlanınca Supabase kaydında video kimliği tutulur; bölüm taslak kalır.
6. Bunny webhook'u imzalı olayla kodlama durumunu bildirir. Yalnızca başarıyla kodlanmış video `ready` durumuna alınır.
7. İçerik üreticisi bölümü yönetici incelemesine gönderir.
8. Yönetici içerik lisansı, teknik kalite, yön/format ve hak kontrolünü yapar; yalnızca onay sonrası yayınlar.
9. İzleyici oynatma istediğinde Edge Function oturum, e-posta doğrulama, bölüm/dizi yayın durumu ve erişim koşullarını kontrol eder; kısa ömürlü imzalı oynatma erişimi üretir.
10. Oynatma HLS/ABR üzerinden yapılır; kaynak video dosyası herkese açık URL ile sunulmaz.

## 4. Veritabanı değişiklikleri — yalnızca taslak

Migration geçmişi uzlaştırılmadan canlı veritabanına migration uygulanmayacak.

Gerekli ek alanlar:
- `episodes.stream_provider`
- `episodes.stream_video_id`
- `episodes.stream_status` (pending_upload, uploaded, processing, ready, failed)
- `media_upload_requests.stream_video_id`
- `media_upload_requests.stream_status`
- Webhook tekrarlarını güvenli/idempotent işlemek için olay kimliği ve işlenme zamanı tutan özel bir olay tablosu

Mevcut `video_object_path` alanı geriye dönük kayıtlar için korunacak; yeni akışta Bunny video GUID'si kullanılacak. Kaynak videonun Supabase'e ikinci kez yüklenmesi varsayılan akış olmayacak.

## 5. Güvenlik kapıları

- Bunny API anahtarı yalnızca Supabase Edge Function secret olarak saklanır.
- Kullanıcıya yalnızca kısa ömürlü TUS imzası verilir; imza üretimi sunucuda yapılır.
- Her upload/resume/status isteğinde kullanıcı ve video sahipliği tekrar doğrulanır.
- Webhook imzası doğrulanmadan veritabanı durumu değiştirilmez.
- Webhook olayları idempotent işlenir.
- `ready` olmak otomatik yayın anlamına gelmez; yönetici incelemesi zorunludur.
- Oynatma tokenı yalnızca yayındaki bölüm için üretilir.
- Basic DRM sıradan indirmeyi zorlaştırır; ekran kaydını veya korsan kopyalamayı yüzde yüz engellemez.
- Gerçek testler tamamlanmadan Edge Function deploy edilmez ve canlı sitede oynatma açılmaz.

## 6. Uygulama sırası

1. Bunny hesabı ve tek bir VizoraMax Stream Library oluşturulur; depolama bölgesi seçimi trafik hedefleriyle değerlendirilir.
2. Library ID ve API key alınır. API key sohbete veya GitHub'a yazılmaz; Supabase secret olarak kullanıcı tarafından güvenli şekilde eklenir.
3. Supabase migration geçmişi uzlaştırılır; sağlayıcı kimliği/durum alanları için additive migration hazırlanır.
4. Edge Function'lar: `create-stream-upload`, `complete-stream-upload`, `stream-webhook`, `get-playback-url`.
5. İçerik Stüdyosu TUS akışı Bunny'ye bağlanır.
6. Webhook ile encoding durumları doğrulanır.
7. Oynatıcı HLS veya güvenli embed ile bağlanır; mevcut dikey arayüz ve eylem rayı korunur.
8. Test hesabı ve test videosuyla uçtan uca kontrol yapılır.
9. Yalnızca testler ve kullanıcı onayı sonrası canlı dağıtım değerlendirilir.

## 7. Bu aşamada yapılmayanlar

- Hiçbir canlı Edge Function deploy edilmedi.
- Hiçbir veritabanı migration'ı uygulanmadı.
- `main` dalı değiştirilmedi.
- PR #5 birleştirilmedi.
- Bunny hesabı, video library veya secret oluşturulmadı.
