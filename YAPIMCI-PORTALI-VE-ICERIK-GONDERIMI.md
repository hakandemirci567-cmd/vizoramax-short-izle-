# VizoraMax Short — Yapımcı portalı ve içerik gönderimi

## Yetki modeli
- Yapımcı hesabı `producer_profiles.account_status = active` olmadan içerik oluşturamaz.
- Yapımcı yalnızca kendi taslak dizisini/bölümünü oluşturur ve düzenler.
- Yapımcı içeriği incelemeye gönderebilir; `published` durumuna geçiremez.
- Yayınlama, arşivleme ve inceleme kararı yönetici tarafında kalır.
- Tarayıcı doğrudan tabloya yazmaz; yalnızca kimliği doğrulanmış RPC fonksiyonlarını çağırır.

## Yapımcı akışı
1. Üyelik/başvuru: kimlik doğrulama ve yapımcı profili onayı.
2. Sözleşme: yayın hakları, ülkeler/bölgeler, süre, gelir paylaşımı ve imzalı belge kontrolü.
3. Dizi taslağı: başlık, benzersiz URL slug'ı, açıklama, afiş yolu ve orijinal dil.
4. Bölüm taslakları: bölüm numarası, başlık, açıklama ve süre.
5. İncelemeye gönderim: dizi taslağı en az bir bölüm içerdiğinde gönderilir; taslak bölümler de incelemeye alınır.
6. Sonraki bölümler: yayındaki/incelemedeki diziye yeni bölüm taslağı eklenip ayrıca incelemeye gönderilebilir.
7. Yönetici kararı: lisans ve medya kontrollerinden sonra yayın veya düzeltme/ret.

## Depoya eklenen RPC işlemleri
`supabase/migrations/20261219_producer_portal_rpcs.sql`:
- `producer_create_series`
- `producer_update_series_draft`
- `producer_create_episode`
- `producer_update_episode_draft`
- `producer_submit_series_for_review`
- `producer_submit_episode_for_review`

Fonksiyonlar aktif yapımcı hesabını ve içerik sahipliğini doğrular. Doğrudan istemci tablo yazımı açılmaz. Üretici fonksiyonlarının execute izni yalnızca `authenticated` rolüne verilir; anon ve PUBLIC erişimi kaldırılır.

## Henüz bağlanmayan parçalar
- Yapımcı kayıt/başvuru ekranı ve yönetici onay ekranı.
- Özel video/afiş depolama alanı, dosya boyutu/format kontrolleri ve güvenli yükleme.
- Medya yüklenmeden bölümün incelemeye gönderilmesini engelleyen son kontrol.
- Lisans sözleşmesi imza/ülke/hak süresi doğrulaması.
- Yönetici paneli ve canlı Supabase bağlantısı.

## Yayına çıkış öncesi teknik notlar
- Bu migration, Supabase'in SQL Editor'ında veya kontrollü migration pipeline'ında uygulanıp test edilmelidir.
- RPC fonksiyonları güvenlik testi yapılmadan canlı kullanıcıya açılmamalıdır.
- Slug çakışmaları veritabanı unique kısıtıyla engellenir.
- Bölüm numarası çakışmaları mevcut unique kısıtıyla engellenir.
- Medya depolama ve lisans doğrulaması tamamlanmadan bu metadata akışı tek başına yayın için yeterli değildir.


## İçerik Stüdyosu (çalışma dalı entegrasyonu)

- Etkin ve e-posta doğrulaması tamamlanmış içerik üreticisi hesabı, ortak panelinden `creator-studio.html` sayfasına geçebilir.
- Stüdyo, yalnızca oturum sahibine ait dizi/bölüm taslaklarını RLS ile okur; yeni dizi ve bölüm kayıtlarını güvenli `producer_create_series` ve `producer_create_episode` RPC'leri üzerinden oluşturur.
- Afiş ve bölüm videosu yüklemesi, sunucu tarafında üretilen tek kullanımlık yükleme bileti ile yapılır. Büyük video dosyalarında TUS yükleme, 6 MB parçalar, tekrar deneme ve ilerleme göstergesi kullanılır. Afişler imzalı Storage yüklemesi kullanır.
- Yükleme sonrası `complete-media-upload` doğrulaması çağrılır. Yalnızca doğrulaması tamamlanan video bölümü incelemeye gönderilebilir. İçerik üreticisi yayın yapamaz; yayın kararı yönetici tarafında kalır.
- Bu arayüz Edge Function'ların dağıtılmış ve Storage bucket'larının hazır olduğunu varsaymaz. Servis yoksa açık hata verir; yüklenmiş gibi davranmaz.
- Kod yalnızca `jarvis/platform-integration-audit` dalına eklenmiştir. Migration uygulanmadı, Edge Function dağıtılmadı, canlı site veya ana dal değiştirilmedi.
