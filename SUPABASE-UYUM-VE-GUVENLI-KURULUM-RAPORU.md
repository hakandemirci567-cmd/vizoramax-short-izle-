# VizoraMax Short — Supabase uyum ve güvenli kurulum raporu

**Durum:** İnceleme raporu; canlı veritabanında değişiklik yapılmadı.  
**İncelenen hedef:** Supabase projesi `VizoraMax-izle` (Frankfurt), kullanıcının SQL Editor'den aktardığı sonuçlar ve GitHub deposundaki SQL dosyaları.  
**Kod dalı:** `jarvis/platform-integration-audit`

## 1. Şu an doğrulanabilen veritabanı durumu

Kullanıcının 22.12.2026 tarihinde SQL Editor'den aktardığı sonuçlarda şu tablolar listelendi (isimler kullanıcı tarafından aktarıldığı biçimiyle yazılmıştır):

- `Ad_campaigns`
- `Episodes`
- `Favorites`
- `Payment_event`
- `Playback_evente`
- `Profiles`
- `Series`
- `Subscritions`
- `User_roles`
- `Wacth_history`

Aynı kontrolde:
- `brand_partners` mevcut değil (`false`).
- `public.is_admin()` mevcut değil / güvenlik kontrolü hazır değil (`admin_security_ready = false`).
- `audit_logs`, `producer_ledger`, `producer_profiles`, `vip_memberships` için kontrol sorgusu satır döndürmedi.
- Dört tablo için sonuç: `Success. No rows returned`.

Bu bulgular, mevcut veritabanının depodaki hedef şemayla aynı kurulum aşamasında olmadığını gösterir. Ancak aktarılan tablo adlarının büyük/küçük harf ve yazım doğruluğu henüz doğrudan katalog çıktısıyla teyit edilmedi.

## 2. GitHub deposundaki hedef şema

`supabase/schema.sql` şu temel tabloları tanımlıyor:

- `profiles`, `producer_profiles`, `series`, `episodes`
- `favorites`, `watch_progress`, `license_agreements`
- `vip_memberships`, `ad_events`, `producer_ledger`, `audit_logs`

Ayrıca `is_admin()`, `owns_producer_profile()`, `owns_series()` fonksiyonları ve RLS politikaları bulunuyor.

Daha sonraki migration'lar gelir paylaşımı, ödeme kontrolleri, MFA/AAL2, içerik inceleme geçmişi, yapımcı RPC'leri ve özel medya depolamasını ekliyor. Partner bandı migration'ı bunlardan sonra geliyor ve `public.is_admin()` fonksiyonunun varlığını ön koşul olarak kontrol ediyor.

## 3. Kurulum için engeller ve riskler

### Engelleyici: hedef şema ile mevcut veritabanı uyuşmazlığı
Mevcut veritabanında hedef şemanın önemli tabloları görünmüyor. `schema.sql` dosyası yeni/boş veritabanı başlangıç şemasıdır; mevcut tabloların üstüne körlemesine uygulanmamalıdır. Aynı adlı tabloların var olması da kolon, constraint, RLS ve veri uyumunu kanıtlamaz.

### Engelleyici: yönetici yetki fonksiyonu doğrulanmadı
Partner bandı migration'ı `public.is_admin()` gerektiriyor. Kullanıcının son kontrolü bu fonksiyonun bulunmadığını gösterdi. Bu nedenle `20261222_partner_brand_carousel.sql` mevcut veritabanında şu aşamada çalıştırılmamalıdır.

### Önemli: manuel SQL Editor sırası ile CLI migration geçmişi farklıdır
Kurulum kılavuzu SQL dosyalarını elle, sırayla çalıştırmayı tarif ediyor. Migration dosya adları Supabase CLI'nin standart benzersiz timestamp geçmişi olarak düzenlenmiş değil. Bu dosyaları CLI ile doğrudan uygulamak için ayrıca kontrollü migration geçmişi planı gerekir.

### Önemli: doğrulama sorgularının kısmi kurulumda hata vermemesi gerekir
Önceki doğrulama dosyası, mevcut olmayabilecek tabloya `::regclass` ile doğrudan başvuruyor ve olmayan `is_admin()` fonksiyonunu `::regprocedure` ile çözümlemeye çalışıyordu. Ayrıca `brand_partners` yokken tabloyu doğrudan sorguluyordu. Bu durum kurulumun ortasında doğrulama betiğinin hata vermesine neden olabilirdi. Bu branch'te doğrulama dosyası, eksik tablo/fonksiyonları katalogdan `exists=false` olarak raporlayacak şekilde güvenli hâle getirildi.

## 4. Güvenli sonraki sıra

1. Mevcut veritabanının gerçek tablo/kolon/RLS envanteri salt-okunur biçimde alınmalı.
2. Depodaki hedef şema ile mevcut veritabanı arasında tablo ve kolon bazlı fark analizi yapılmalı.
3. Veri varsa yedek ve geri dönüş planı olmadan şema değişikliği yapılmamalı.
4. Eski tabloların verileri gerekiyorsa hedef modele açık eşleme ve doğrulama planı hazırlanmalı.
5. Temel şema ve migration'lar yalnızca doğrulanmış ön koşullarla, test ortamında uygulanmalı.
6. Admin MFA/AAL2 ve RLS kontrolleri tamamlanmadan partner bandı migration'ı uygulanmamalı.
7. Edge Function'lar deploy edilmeden upload/playback akışlarının canlı çalıştığı varsayılmamalı.

## 5. Canlıya geçişte ayrıca tamamlanması gerekenler

- Auth kayıt/giriş, e-posta doğrulama ve şifre kurtarma akışlarının gerçek frontend bağlantısı.
- Admin ve içerik üreticisi rol atama sürecinin güvenilir sunucu tarafında yönetilmesi.
- Özel video/afiş bucket'ları, upload ve kısa ömürlü playback URL'lerinin test edilmesi.
- Video transcoding/HLS ve CDN.
- VIP ödeme sağlayıcısı webhook doğrulaması, ülke/para birimi ve vergi kuralları.
- Reklam sağlayıcısı olay doğrulaması ve gelir mutabakatı.
- Yedekleme, izleme, hata kayıtları, rate limit ve kötüye kullanım testleri.

## 6. Güvenlik sınırı

Bu rapor ve doğrulama betiği salt-okunur inceleme içindir. Supabase projesine bağlanıp herhangi bir SQL çalıştırıldığı iddia edilmemektedir. GitHub'da dosya bulunması migration'ın Supabase'e uygulandığı anlamına gelmez. `service_role` anahtarı tarayıcıya, mobil uygulamaya veya sohbet mesajına konulmamalıdır.

**Karar:** Mevcut veritabanı için şu anda güvenli olan işlem inceleme ve fark tespitidir; migration uygulamak veya eski şemayı silip yeniden kurmak değildir.
