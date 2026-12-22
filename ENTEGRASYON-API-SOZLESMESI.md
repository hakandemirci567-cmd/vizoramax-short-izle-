# VizoraMax Short — istemci/backend entegrasyon sözleşmesi

**Durum:** Uygulama hazırlığı. Supabase'de özel video/kapak bucket'ları ve sunucuya özel upload-ticket tablosu oluşturuldu; Edge Function kaynakları çalışma dalında hazır, henüz deploy edilmedi.
**Hedef dal:** `jarvis/platform-integration-audit`
**Kapsam:** Mevcut statik web arayüzünün Supabase'e bağlanması öncesi istemci davranışları ve kabul testleri.

## 1. Mevcut durum

Mevcut `index.html` prototipi gerçek bir video oynatıcı, Supabase oturum yönetimi veya backend API bağlantısı içermiyor. Görüntülenme/ilerleme gibi bazı davranışlar demo JavaScript akışları. Bu nedenle ekranda çalışan bir buton veya sayaç, verinin veritabanına kaydedildiği anlamına gelmez.

Bu doküman entegrasyon için sınırları tanımlar; mevcut arayüz dosyasını değiştirmez.

## 2. Güvenli entegrasyon ilkeleri

- Tarayıcıya yalnızca Supabase publishable/anon anahtarı konabilir; `service_role`, ödeme sağlayıcısı secret'ı ve webhook secret'ı kesinlikle konamaz.
- Kullanıcı kimliği ve yetkisi istemciden gelen rol metnine göre belirlenemez. Yönetici/üretici yetkisi sunucuda doğrulanır.
- Kullanıcıya ait favori ve izleme geçmişi yalnızca oturum sahibinin kayıtlarıyla sınırlandırılır.
- Video dosyaları public bucket'a taşınmaz. Oynatma URL'si yalnızca doğrulanmış bölüm için sunucu tarafından kısa süreli verilir.
- Başarısız ağ isteğinde arayüz sahte başarı göstermemeli; yeniden deneme ve anlaşılır hata sunmalıdır.
- Hassas finansal/üyelik kayıtları istemci tarafından doğrudan yazılamaz.

## 3. Mevcut Edge Function sözleşmeleri

### 3.1 `create-media-upload`

**İstek:** POST, Bearer oturumu ve JSON gövdesi.

Video örneği:
```json
{
  "media_kind": "video",
  "series_id": "SERIES_UUID",
  "episode_id": "EPISODE_UUID",
  "file_name": "episode-01.mp4",
  "content_type": "video/mp4",
  "file_size_bytes": 82400000
}
```

Kapak örneği:
```json
{
  "media_kind": "cover",
  "series_id": "SERIES_UUID",
  "file_name": "cover.webp",
  "content_type": "image/webp",
  "file_size_bytes": 640000
}
```

Başarılı yanıtta `upload_id`, `bucket`, `path`, `token`, `upload_method`, video için `upload_endpoint` ve `expires_in` döner. Video dosyaları 6 MB üzeri olabileceği için TUS resumable upload kullanır; signed token `x-signature` başlığında gönderilir. Kapak görselleri `uploadToSignedUrl` kullanır. Token veya signed URL uygulama loglarına yazılmamalıdır.

**Sunucu tarafı kontroller:** doğrulanmış oturum, aktif içerik üreticisi, sahip olunan dizi/bölüm, taslak bölüm, uzantı/MIME eşleşmesi, dosya boyutu, kullanıcı başına saatlik/günlük kota, 2 saatlik signed upload ticket ve sunucu tarafı upload ledger kaydı.

**Yayın öncesi zorunlu ek kontroller:** istek boyutu ve kullanıcı başına limit; gerçek dosya imzası/MIME tespiti; tamamlanan nesnenin varlık/boyut doğrulaması; virüs taraması; süre/çözünürlük/codec probu; medya işleme kuyruğu. Uzantı ve istemcinin bildirdiği MIME tek başına güvenli doğrulama değildir.



### 3.2 `complete-media-upload`

**İstek:** POST, Bearer oturumu ve JSON gövdesi.

```json
{
  "upload_id": "UPLOAD_UUID"
}
```

Yükleme tamamlandıktan sonra bu endpoint nesnenin gerçekten bulunduğunu, boyut/MIME metadatasını ve dosya imzasını kontrol eder. Uygunsa `episodes.video_object_path` veya `series.poster_path` alanını günceller ve upload ledger kaydını tamamlandı olarak işaretler. Hatalı dosya silinir ve istek reddedilir.

**Sınır:** Bu kontrol antivirüs taraması veya video transcoding değildir. Bu iki işlem tamamlanmadan içerik otomatik yayımlanamaz; bölüm taslakta/incelemede kalmalıdır.

### 3.3 `get-playback-url`

**İstek:** POST, Bearer oturumu ve JSON gövdesi.

```json
{
  "episode_id": "EPISODE_UUID"
}
```

Başarılı yanıtta `playback_url`, `expires_in` (600 saniye / 10 dakika) ve `episode_id` döner. İstemci URL'yi kalıcı depolamamalı; 10 dakikalık süre dolarsa aynı endpoint'ten yeniden istemelidir.

**Sunucu tarafı kontroller:** e-posta doğrulanmış kullanıcı oturumu, yayımlanmış bölüm ve dizi, beklenen üretici/dizi/bölüm yol öneki, tamamlanmış upload ledger kaydı ve `series-source` özel bucket'ından 600 saniyelik imzalı URL.

**Ürün kararı:** VIP şu an reklamsız üyelik olarak tanımlandığı için oynatma yetkisi VIP'e bağlanmamalı; ancak reklam gösterimi üyelik durumuna göre atlanmalıdır. VIP'e özel içerik kararı ileride alınırsa ayrı sunucu tarafı entitlement kontrolü eklenmeden içerik erişimi açılmamalıdır.

### 3.4 `get-series-artwork-url`

**İstek:** POST, Bearer oturumu ve JSON gövdesi.

```json
{
  "series_id": "SERIES_UUID"
}
```

Yayımlanmış dizilerin kapakları veya içerik üreticisinin kendi taslak dizisinin kapağı için `series-artwork` özel bucket'ından 90 saniyelik imzalı URL döner. İstemci URL'yi kalıcı depolamamalı; süresi dolunca yeniden istemelidir.

**Depolama ayrımı:** `series-source` ham video yüklemeleri, `series-artwork` özel kapak görselleri içindir. `series-streams` ileride transcoding sonrası HLS playlist/segmentleri için ayrılmıştır; henüz medya işleme servisi bağlı değildir.

## 4. İstemci akışlarının beklenen davranışı

### Oturum
1. Kayıt/giriş Supabase Auth üzerinden yapılır.
2. E-posta doğrulaması tamamlanmadan doğrulanmış hesap gerektiren işlemler açılmaz.
3. Şifre sıfırlama bağlantısı güvenli dönüş adresine yönlendirilir.
4. Oturum yenileme ve çıkış Supabase SDK üzerinden yapılır.
5. Admin/producer menülerinin gizlenmesi yalnızca görsel kontroldür; gerçek yetki her API/DB işleminde sunucuda doğrulanır.

### Katalog ve oynatma
1. Katalog yalnızca yayımlanmış dizileri ve yayımlanmış bölümleri gösterir.
2. Bölüm açıldığında istemci playback URL ister.
3. Oynatıcı dikey mobil ekrana öncelik verir; medya oranını koruyarak görüntüyü kırpmadan gösterir. Kaynak yataysa zorla dikey kırpma yerine uyumlu yerleşim kullanılır.
4. Video ortasında reklam oynatılmaz. Reklam yalnızca bölüm tamamlandıktan sonra, ücretsiz hesaplarda gösterilir.
5. VIP aktifse bölüm sonu reklamı atlanır.
6. Oynatma ilerlemesi aralıklı ve bölüm tamamlandığında kaydedilir; ağ kesilirse yerel geçici kuyruk kullanılır ve yeniden bağlantıda senkronize edilir.
7. Favori/listem ve altyazı tercihleri kullanıcı hesabına bağlı saklanır.

### Ödeme ve üyelik
- VIP üyelik durumu yalnızca doğrulanmış ödeme sağlayıcısı webhook'u veya güvenilir sunucu süreci tarafından güncellenir.
- İstemcinin ödeme dönüş sayfası tek başına üyeliği aktif etmez.
- Webhook imzası, olay kimliği tekrarları ve idempotency kontrol edilmelidir.
- Türkiye fiyatları mevcut ürün kararına göre aylık 599 TL ve yıllık 5.990 TL'dir; başka ülkelerde yerel para birimi ve vergi/ödeme yöntemi doğrulaması ayrıca yapılmalıdır.

## 5. Entegrasyon kabul testleri

Aşağıdaki testler staging ortamında gerçek hesaplarla yapılmadan canlıya geçiş onayı verilmemelidir.

| Alan | Test | Beklenen sonuç |
|---|---|---|
| Auth | Doğrulanmamış e-posta ile giriş | Doğrulama akışı açık, yetkili işlemler kapalı |
| Yetki | Normal kullanıcı admin endpoint'ine erişir | 401/403; hiçbir veri değişmez |
| Yetki | Üretici başka üreticinin bölümüne upload ister | 403; upload bileti üretilmez |
| Upload | Sahte MIME/yanlış dosya uzantısı | Reddedilir |
| Upload | Limit üstü veya bozuk medya | Sunucu tarafında reddedilir/karantinaya alınır |
| Playback | Taslak bölüm istenir | 404 |
| Playback | Süresi dolmuş signed URL | İstemci yeni URL ister; kalıcı URL kullanmaz |
| RLS | Kullanıcı başka hesabın favorisini okur/değiştirir | Erişim reddedilir |
| VIP | Aktif VIP kullanıcı bölüm sonuna gelir | Reklam atlanır |
| VIP | Ücretsiz kullanıcı bölüm sonuna gelir | Bölüm sonu reklam akışı başlar |
| Ödeme | Sahte veya tekrarlı webhook | Üyelik yanlış aktive olmaz; olay idempotent işlenir |
| Yönetim | Admin MFA seviyesi yetersiz | Yönetici işlemi reddedilir |

## 6. Canlıya geçiş kapıları

Aşağıdaki maddeler tamamlanmadan bu doküman bir canlıya geçiş onayı değildir:

- [ ] Gerçek Supabase tablo/kolon/RLS envanteri çıkarıldı ve hedef şemayla farkı çözüldü.
- [ ] Temiz staging veritabanında migration sırası baştan sona test edildi.
- [ ] Admin rolü güvenilir sunucu tarafından atanıyor; MFA/AAL2 doğrulandı.
- [ ] Edge Function'lar staging'e deploy edildi ve yetkisiz erişim testleri geçti.
- [ ] Upload medya doğrulama ve rate limit kontrolleri tamamlandı.
- [ ] HLS/transcoding ve CDN iş akışı çalışıyor.
- [ ] Auth, katalog, player, favori ve izleme geçmişi uçtan uca test edildi.
- [ ] VIP ödeme webhook'u ve bölüm sonu reklam kuralı doğrulandı.
- [ ] Yedekleme, geri dönüş, log/uyarı ve hata izleme hazır.
- [ ] Mobil Android ve farklı ekran boyutlarında player testi geçti.

**Sonuç:** Özel depolama bucket'ları ve upload ledger canlı Supabase projesinde hazırdır. Dört Edge Function kaynak dosyası yalnızca çalışma dalındadır; henüz deploy edilmedi. Gerçek hesaplarla staging upload, doğrulama, playback, TUS ve kötü amaçlı medya testleri tamamlanmadan canlı dağıtım yapılmamalıdır.
