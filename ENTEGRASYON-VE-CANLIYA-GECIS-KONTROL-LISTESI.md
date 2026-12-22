# VizoraMax Short — entegrasyon ve canlıya geçiş kontrol listesi

Bu dosya mevcut ana arayüzü değiştirmeden, eksikleri kontrollü biçimde kapatmak için hazırlanmıştır.

## Koruma kuralı
- `main/index.html` korunur; bu çalışma dalı üzerinden ilerlenir.
- Ana dala birleştirme ve canlıya alma, değişiklikler test edilip kullanıcı onayı alınmadan yapılmaz.
- Hiçbir gizli anahtar, service-role anahtarı veya ödeme sırrı HTML/JavaScript içine yazılmaz.

## Kod incelemesinde doğrulanan mevcut durum
- Ana `index.html` yaklaşık 1,1 MB tek dosyalı arayüzdür.
- Ana dosyada `<video>`, Supabase istemci bağlantısı, Auth çağrısı veya `fetch()` tabanlı backend bağlantısı bulunmadı.
- Ana dosyada `localStorage` / `sessionStorage` yok; kullanıcı, favori, geçmiş, VIP, başvuru ve içerik verilerinin bir kısmı bellekteki demo durumundan yönetiliyor.
- İzlenme değerleri zamanlayıcıyla rastgele değiştiriliyor; oynatma ilerlemesi gerçek medya zamanından değil simülasyondan geliyor.
- Satın alma, sosyal giriş ve bazı başvuru/yükleme akışları demo bildirimiyle sonlanıyor.
- Depoda Supabase şeması, RLS politikaları, üretici/finans/güvenlik migration'ları ve iki Edge Function kaynak kodu var. Dosyaların depoda bulunması, Supabase'e uygulanmış veya deploy edilmiş olduklarını kanıtlamaz.

## Uygulama sırası

### 1. Supabase kurulumunu doğrula
- Doğru proje URL'si ve anon/publishable anahtarını doğrula.
- Migration'ları mevcut proje durumuna göre sırayla karşılaştır; körlemesine yeniden çalıştırma.
- `verify_installation.sql` sonuçlarını incele.
- RLS, bucket'lar, Auth URL ayarları, e-posta şablonları ve Edge Function deploy durumunu doğrula.
- Service-role anahtarı yalnızca Supabase secrets/server-side ortamında kalmalı.

### 2. Gerçek üyelik ve kullanıcı verileri
- Supabase Auth kayıt/giriş/çıkış, e-posta doğrulama, şifre sıfırlama ve oturum yenileme.
- Profil, favoriler ve izleme ilerlemesini kullanıcı hesabına bağlama.
- UI içindeki demo hesap/rol değişimini kaldırıp yetkiyi JWT app_metadata ve sunucu politikalarıyla doğrulama.

### 3. Katalog ve yönetici/içerik üreticisi akışları
- Dizi/bölüm verilerini veritabanından okuma.
- Yönetici onayı, yayınlama ve denetim kayıtlarını sunucu kontrollü RPC/Edge Function üzerinden yürütme.
- Üretici yalnızca kendi taslaklarına ve gönderilerine erişebilmeli.
- İstemci tarafından finansal tutar, rol veya yayın durumu belirlenememeli.

### 4. Video
- Özel bucket ve yükleme/playback Edge Function'larını deploy etmeden önce test et.
- Yükleme sonrasında medya varlığını episode kaydına güvenli şekilde bağla.
- Gerçek `<video>` oynatıcı, imzalı URL yenileme, hata/yeniden deneme, altyazı ve dikey mobil kontrollerini ekle.
- Yatay kaynakları zorla kırpmadan uygun contain/crop davranışı uygula.

### 5. Ortak marka bandı
- Bu dalda `brand_partners` tablosu için migration hazırlandı.
- Yalnızca `is_active = true` ve `permission_confirmed = true` olan markalar herkese açık okunabilir.
- Yönetici ekleme/düzenleme/sıralama yetkisi `is_admin()` ile sınırlandırılır.
- Ön yüz bandı, marka kayıtları ve izinli logo dosyaları bağlandıktan sonra sağdan sola kesintisiz akacak şekilde uygulanmalı.
- Gerçek anlaşma ve logo kullanım izni doğrulanmadan marka eklenmemeli.

### 6. VIP, reklam ve finans
- Türkiye VIP fiyatları: 599 TL/ay ve 5.990 TL/yıl; ödeme sağlayıcısı ve webhook seçimi/kurulumu gerekir.
- VIP durumu yalnızca doğrulanmış ödeme webhook'u ile güncellenmeli.
- Bölüm sonu reklamı, reklam sağlayıcısı ve doğrulanmış olay kayıtlarıyla entegre edilmeli.
- Standart gelir paylaşımı %60 platform / %40 içerik üreticisi; hesaplama, mutabakat, onay ve ödeme kayıtları sunucu tarafında yapılmalı.

## Canlıya geçiş için dış bağımlılıklar
Aşağıdakiler GitHub koduyla tek başına tamamlanamaz:
- Supabase projesine erişim ve migration/secret/function kurulumu.
- Video depolama/CDN sağlayıcısı hesabı ve yapılandırması.
- Ödeme sağlayıcısı işyeri hesabı, API bilgileri ve webhook kurulumu.
- Reklam ağı hesabı ve onayları.
- Gerçek ortaklık ve logo kullanım izinleri.

Bu bağımlılıklar sağlanmadan canlı üyelik, ödeme, reklam, güvenli video ve gerçek ortak marka listesi tamamlandı diye işaretlenmemelidir.
