# VizoraMax Short — canlı katalog entegrasyonu

## Eklenen dosyalar

- `catalog.html`: Mobil uyumlu siyah-altın-mor katalog ve dizi ayrıntı penceresi.
- `catalog-client.js`: Supabase JavaScript istemcisi ile canlı katalog sorguları.
- `partner-entry.js`: Ana ekrandan katalog sayfasına giden Gerçek Katalog bağlantısı.

## Veri kaynağı

Katalog, yalnızca `public.series` tablosunda `status = 'published'` olan kayıtları okur. Sıralama `sort_order` ve `created_at` alanlarıyla yapılır. Bölüm listesi, yalnızca yayınlanmış `public.episodes` kayıtlarından oluşturulur. Ortak marka adları ise yalnızca `is_active = true` ve `permission_confirmed = true` olan `brand_partners` kayıtlarından alınır.

İstemcide yalnızca Supabase publishable key kullanılır. Service-role/secret key bulunmaz. Veritabanında series, episodes ve brand_partners tabloları için RLS etkin; herkese açık SELECT yetkileri ve yayın durumuna göre satır politikaları doğrulandı.

## Şu anki canlı veritabanı durumu

Kontrol anında:
- series: 0 kayıt
- episodes: 0 kayıt
- brand_partners: 0 kayıt

Dolayısıyla katalog bağlantısı başarılı olduğunda doğru şekilde boş katalog durumu gösterir; örnek veya sahte dizi eklemez.

## Henüz tamamlanmayan parçalar

- Kapalı `series-artwork` bucket içindeki afişler için ayrı `get-public-series-artwork-urls` Edge Function kaynak kodu eklendi. İşlev yalnızca yayınlanmış dizileri, tamamlanmış yükleme kayıtlarını ve beklenen üretici/dizi/afiş yolunu doğruladıktan sonra 15 dakikalık imzalı URL üretir. Katalog istemcisi bu işlevi çağırır; işlev dağıtılmamışsa katalog harfli görsel yer tutucularıyla çalışmaya devam eder. İşlev henüz Supabase'e dağıtılmadı.
- Gerçek video oynatma ve imzalı HLS URL akışı bu katalog sayfasında henüz bağlanmadı. Mevcut `get-playback-url` işlevi de henüz dağıtılmadı. Bölümler listelenir, ancak sahte oynatıcı açılmaz.
- İçerik eklenmesi ve yayınlanması için üretici/yönetici iş akışı ve gerçek video dönüştürme hattı tamamlanmalıdır.

## Güvenli dağıtım

Bu geliştirme yalnızca `jarvis/platform-integration-audit` dalındadır. `main` dalına birleştirilmedi, GitHub Pages canlı sürümüne dağıtılmadı ve Supabase veritabanına yazma/değişiklik yapılmadı.


## Güvenli bölüm oynatıcı (hazırlık)

- Katalogdaki yayınlanmış bölüm satırları `player.html?episode=<uuid>` adresine yönlenir.
- `player-client.js` bölüm ve dizi kaydını doğrular, oturumu kontrol eder ve `get-playback-url` Edge Function üzerinden imzalı video URL'si ister.
- Oynatıcı dikey tam ekran alan, bölüm listesi, paylaşım ve hız seçeneklerini içerir. Altyazı dosyası henüz bulunmadığından altyazı düğmesi mevcut olmadığını açıkça bildirir.
- İşlev henüz Supabase'e dağıtılmadığı ve doğrulanmış video yüklemesi olmadığı için gerçek oynatma şu anda çalışır durumda değildir. Arayüz bu durumda sahte video göstermez.
- Mevcut Edge Function kaynak kodu `series-source` içindeki kaynak video dosyasına imzalı URL verir. HLS dönüştürme/stream işleme hattı henüz mevcut değildir; bu aşama sonraki yayın öncesi teknik gereksinimdir.
