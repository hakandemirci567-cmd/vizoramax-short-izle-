# VizoraMax Short — Medya bağlama ve incelemeye gönderme kontrolleri

Bu migration, dosya yüklemenin tek başına yeterli olmadığı kritik adımı tamamlar: yüklenen özel Storage nesnesi, yalnızca sahibinin kendi taslak dizi/bölüm kaydına bağlanabilir.

## Eklenen güvenli işlemler
- `producer_set_episode_video_asset`: bölümün sahibini, taslak durumunu, beklenen klasör yolunu ve Storage nesnesinin gerçekten varlığını doğrular; sonra `video_asset_path` alanını günceller.
- `producer_set_series_cover_asset`: aynı doğrulamayı dizi afişi için yapar.
- Dizi incelemeye gönderilirken tüm taslak bölümlerin video dosyalarının gerçekten yüklenmiş olması zorunludur.
- Yayındaki diziye sonradan eklenen bölüm, video yüklenmeden incelemeye gönderilemez.
- İçerik geçmişi trigger'ında fiziksel `episodes` tablo adı, kayıt şemasının beklediği tekil `episode` değerine çevrilir. Bu, önceki migration'daki kontrol kısıtı uyuşmazlığını giderir.

## Migration
`supabase/migrations/20261219_media_attachment_and_submission_checks.sql`

## Uygulama sırası
1. `supabase/schema.sql` (yalnızca yeni/boş Supabase projesinin başlangıç şeması için).
2. `supabase/migrations/` altındaki tarih sıralı migration dosyaları.
3. Edge Function deploy işlemleri.

Bu SQL dosyaları henüz Supabase projesine uygulanmış değildir. Uygulamadan önce proje yedeği, migration sırası ve SQL Editor çıktısı kontrol edilmelidir.
