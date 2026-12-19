# VizoraMax Short — Özel medya depolama ve yükleme güvenliği

## Depolama kararı
İki ayrı özel (private) Supabase Storage alanı tanımlandı:
- `vizoramax-private-videos`: MP4, WebM ve QuickTime; dosya başına üst sınır 512 MiB.
- `vizoramax-private-covers`: JPEG, PNG ve WebP; dosya başına üst sınır 20 MiB.

İki alan da herkese açık değildir. Anonim ziyaretçiler için doğrudan dosya okuma politikası oluşturulmaz.

## Dosya yolu standardı
- Video: `producer_profile_id/series_id/episode_id/dosya.mp4`
- Afiş: `producer_profile_id/series_id/afis.webp`

Yükleme politikaları oturum açmış kullanıcının aktif yapımcı profiline, sahip olduğu diziye ve ilgili bölümün taslak durumuna bakar. Afiş yükleme yalnızca yapımcının kendi taslak dizisine açıktır. Yapımcı, incelemeye gönderilmiş bölümün/dizinin dosyasını istemci üzerinden değiştiremez.

## Oynatma güvenliği
Özel bucket dosyaları doğrudan kalıcı herkese açık URL ile oynatılmayacak. İzleyici için sonraki aşamada sunucu/Edge Function:
1. Dizinin ve bölümün yayımlanmış olduğunu doğrular.
2. VIP/ücretsiz erişim ve reklam akışını kontrol eder.
3. Kısa ömürlü imzalı oynatma URL'si üretir.
4. Gerekirse kullanıcıya özel filigran/izleme kimliği uygular.

Service role anahtarı hiçbir zaman tarayıcıya, mobil uygulamaya veya GitHub deposuna konulmaz.

## Depoya eklenen migration
`supabase/migrations/20261219_private_media_storage.sql`

Bu migration bucket'ları ve Storage RLS politikalarını tanımlar. GitHub'a kaydedilmiş olması Supabase projesinde otomatik etkinleştiği anlamına gelmez.

## Canlıya geçmeden önce
- Supabase Storage plan limitleri ve gerçek dosya boyutu/format sınırları doğrulanmalı.
- Yükleme akışında dosya uzantısına ek olarak MIME ve gerçek medya içeriği sunucu tarafında kontrol edilmeli.
- Büyük dosyalar için resumable/TUS yükleme ve ağ kesintisi devam ettirme uygulanmalı.
- Video dönüştürme, poster/thumbnail üretimi, HLS/DASH paketleme ve CDN dağıtımı kurulmalı.
- Signed URL süresi, oturum iptali ve erişim logları test edilmeli.
- Silme/yeniden yükleme ve incelemeden geri dönme akışları test edilmeli.
