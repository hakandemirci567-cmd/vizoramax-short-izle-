# Cloudflare R2 — VizoraMax Short kurulum rehberi

Bu rehber yalnızca geliştirme hazırlığı içindir. Hesap, bucket, API token veya Worker oluşturmaz; ücretli işlem başlatmaz.

## Güvenlik ve bütçe kuralları

- Cloudflare hesabına kayıt ücretsizdir; R2 kullanımı kotaya bağlıdır.
- İlk test için yalnızca R2 Standard kullanın.
- Bucket public yapılmayacak.
- Ücretli Workers planına geçilmeyecek.
- R2 için ödeme yöntemi eklemeden önce Cloudflare panelinde güncel hesap/billing koşulları kontrol edilecek.
- Aylık 10 USD harcama sınırı aşılmayacak; ücretli kullanım açılmadan önce kullanıcıdan onay alınacak.
- R2 Access Key ID ve Secret Access Key hiçbir zaman GitHub'a, tarayıcıya veya sohbet mesajına konulmayacak.

## 1. R2 bucket

Cloudflare Dashboard içinde R2 Object Storage bölümünden tek bir private bucket oluşturulacak:

`vizoramax-media`

Bucket public erişime açılmayacak. Nesne anahtarları aşağıdaki gibi ayrılacak:

- `source/{producer_id}/{series_id}/{episode_id}/{random_id}.mp4`
- `hls/{producer_id}/{series_id}/{episode_id}/master.m3u8`
- `hls/{producer_id}/{series_id}/{episode_id}/v720/index.m3u8`
- `hls/{producer_id}/{series_id}/{episode_id}/v720/seg-00001.ts`
- `artwork/{producer_id}/{series_id}/{random_id}.webp`

Bucket ve isimler oluşturulmadan önce hesapta aynı isimli mevcut kaynak olup olmadığı kontrol edilecek.

## 2. CORS

Tarayıcıdan R2'ye doğrudan yükleme/oynatma için bucket CORS yapılandırması gereklidir. İlk testte yalnızca şu origin'lere izin verilecek:

- `https://hakandemirci567-cmd.github.io`
- `https://www.vizoramaxshortizle.com`
- Yerel test gerekiyorsa `http://localhost:5173`

İlk yükleme testinde yalnızca gerekli PUT/GET/HEAD/OPTIONS metotları ve gerekli başlıklar açılmalı; wildcard origin kullanılmamalı. Üretim yapılandırması R2 S3 API ve özel erişim mimarisi test edildikten sonra kesinleştirilecek.

Örnek başlangıç CORS kuralı (Cloudflare panelinin kabul ettiği JSON şemasına göre uygulanmalı):

```json
[
  {
    "AllowedOrigins": [
      "https://hakandemirci567-cmd.github.io",
      "https://www.vizoramaxshortizle.com"
    ],
    "AllowedMethods": ["GET", "HEAD", "PUT"],
    "AllowedHeaders": ["Content-Type", "Content-Length", "Range"],
    "ExposeHeaders": ["ETag", "Content-Length", "Content-Range", "Accept-Ranges"],
    "MaxAgeSeconds": 3600
  }
]
```

## 3. R2 erişim anahtarları

R2 için yalnızca gerekli bucket'a erişebilen, mümkün olan en dar yetkili bir S3 API token oluşturulmalı. Yetkiler sadece gereken nesne işlemleriyle sınırlı olmalı; hesap genelinde yönetim izni verilmemeli.

Gerekli sunucu tarafı secret adları:

- `R2_ACCOUNT_ID`
- `R2_ACCESS_KEY_ID`
- `R2_SECRET_ACCESS_KEY`
- `R2_BUCKET_NAME` = `vizoramax-media`

Bu değerler Supabase Edge Function Secrets bölümüne girilecek. Henüz hiçbir secret girilmedi. Secret değerleri GitHub'a veya frontend koduna eklenmeyecek.

## 4. Uygulama sözleşmesi

Yeni servisler eski Supabase Storage servislerini hemen değiştirmeyecek:

- `create-r2-media-upload`: oturum, doğrulanmış e-posta, aktif içerik üreticisi, dizi/bölüm sahipliği ve kota kontrolünden sonra kısa ömürlü presigned PUT URL üretir.
- `complete-r2-media-upload`: R2 HEAD metadata, dosya boyutu ve ilk bayt imzasını doğrular; mevcut server-only upload ledger'a kayıt/sonuç yazar.
- `get-r2-playback-url`: yalnızca yayınlanmış dizi/bölüm ve doğrulanmış medya kaydı için kısa ömürlü GET URL üretir.
- Yüklenen ham video, HLS işleme tamamlanmadan ve yönetici onayı verilmeden yayınlanmaz.
- R2 tek başına transcode/HLS üretmez. İlk entegrasyon testi yalnızca özel depoya yükleme ve kontrollü MP4 erişimini doğrular. HLS/FFmpeg aşaması ayrı test kapısıdır.

## 5. Test kapıları

1. Bucket private ve CORS kısıtlı olmalı.
2. Presigned PUT süresi dolunca yükleme reddedilmeli.
3. Yetkisiz kullanıcı upload ticket alamamalı.
4. Başka içerik üreticisinin dizi/bölümüne yükleme reddedilmeli.
5. Yanlış dosya boyutu/MIME/imza reddedilmeli.
6. Taslak veya incelemedeki bölüm için playback URL verilmemeli.
7. Yayındaki bölüm için yalnızca kısa ömürlü erişim URL'si verilmeli.
8. HLS çıktısı doğrulanmadan yayın durumu değişmemeli.
9. Gerçek testler tamamlanmadan deploy veya canlı geçiş yapılmamalı.

## 6. Şimdiki durum

- [ ] Cloudflare hesabı ve R2 paneli kontrol edildi
- [ ] Private bucket oluşturuldu
- [ ] CORS uygulandı
- [ ] R2 S3 API token oluşturuldu
- [ ] Supabase Edge Function secrets eklendi
- [ ] R2 upload fonksiyonları deploy edilmeden önce test edildi
- [ ] Gerçek yükleme ve playback test edildi
- [ ] HLS işleme ve yönetici onayı doğrulandı

Bu adımların hiçbiri kullanıcı onayı olmadan ücretli kullanım veya canlı deployment başlatmaz.
