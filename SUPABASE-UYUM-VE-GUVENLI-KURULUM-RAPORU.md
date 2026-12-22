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


## 7. Ek kod güvenlik incelemesi (22.12.2026)

Aşağıdaki notlar GitHub'daki SQL ve Edge Function kaynak kodlarının statik okunmasına dayanır. Canlı Supabase davranışı veya deploy edilmiş fonksiyonlar üzerinde test yapılmış değildir.

### Olumlu kontroller
- Upload ve playback Edge Function'ları kullanıcı Bearer token'ını `auth.getUser(token)` ile doğruluyor.
- Service-role anahtarı yalnızca Edge Function ortam değişkeninden okunuyor; istemci koduna gömülmemiş.
- Upload işlemi aktif içerik üreticisi hesabını ve serinin/bölümün sahipliğini kontrol ediyor.
- Video ve kapak dosyaları ayrı private bucket'lara hedefleniyor; dosya yolları üretici/dizi/bölüm kimliklerine göre kapsamlandırılıyor.
- Playback yalnızca yayımlanmış dizi ve bölüme kısa ömürlü (90 saniye) imzalı URL üretiyor.
- İçerik üreticisi RPC fonksiyonlarında `PUBLIC` ve `anon` yürütme yetkileri kaldırılıp `authenticated` rolüne açıkça veriliyor.
- Finansal trigger fonksiyonlarının doğrudan istemci yürütme izinleri kaldırılmış; payout bağlantısı, para birimi ve batch tutarı kontrolleri mevcut.

### Açık geliştirme / test maddeleri

1. **Rate limit ve kötüye kullanım koruması kaynak kodunda görünmüyor.** Upload bileti ve playback URL istekleri için kullanıcı/IP bazlı limit, eşzamanlı istek sınırı ve anormal kullanım alarmı eklenmeli. Gateway limitleri de ayrıca yapılandırılıp test edilmeli.
2. **Medya doğrulaması yalnızca uzantı ve bildirilen MIME türüne dayalı.** Gerçek dosya içeriği sunucu tarafında probelanmalı; zararlı dosya taraması, süre/çözünürlük kontrolü ve standart HLS transcode hattı eklenmeli. Kullanıcıdan gelen süre metadata'sı tek başına güvenilir kabul edilmemeli.
3. **Upload bileti oluşturulması ile tamamlanan upload arasında tamamlanma doğrulaması gerekir.** İmzalı yükleme URL'si verilmesi dosyanın gerçekten ve eksiksiz yüklendiğini kanıtlamaz. Bölüm incelemeye gönderilirken mevcut Storage nesnesinin varlığı kontrol ediliyor; buna ek olarak boyut, MIME ve medya oynatılabilirliği doğrulanmalı.
4. **CORS tek başına erişim kontrolü değildir.** Kodda Origin başlığı olmayan istemcilere de izin veriliyor; bu native istemciler için makul olabilir. Güvenlik Bearer token ve sahiplik kontrollerine dayanmalı; bu kontroller korunmalı. Origin allowlist, rate limit veya kimlik doğrulamanın yerine geçmez.
5. **VIP erişim kuralı ürün kararıyla netleştirilmeli.** Şu an playback fonksiyonu geçerli oturumu ve yayın durumunu kontrol ediyor; VIP üyelik durumunu sorgulamıyor. VIP yalnızca reklamsız üyelik olarak kalacaksa bu beklenen davranış olabilir. Bazı diziler/bölümler VIP'e özel olacaksa ayrıca entitlement kontrolü gerekir.
6. **Başlangıç şeması tekrar çalıştırılabilir migration değildir.** `schema.sql` içinde politikalar doğrudan `create policy` ile kuruluyor; mevcut politikalarla tekrar çalıştırıldığında çakışma yaşanabilir. Bu dosya yalnızca temiz test veritabanında, tek seferlik başlangıç şeması olarak kullanılmalı.
7. **Service-role istisnası operasyonel olarak sınırlandırılmalı.** Service-role RLS'yi aşar. İnteraktif yönetici işlemleri MFA/AAL2 kontrolünü atlayacak biçimde service-role kullanan istemci/endpoint üzerinden yürütülmemeli; yalnızca doğrulanmış sunucu işleri için kullanılmalı.

### Kod incelemesi sonucu
Şu aşamada mevcut kaynak kodda doğrudan ve güvenle uygulanabilecek bir düzeltme yerine, ortam yapılandırması ve test gerektiren açıklar öne çıkıyor. Rate limit sağlayıcısı, gerçek medya işleme hattı ve VIP erişim kararı belirlenmeden varsayımsal kod eklemek doğru değil. Bu nedenle ana uygulama ve Edge Function kaynakları değiştirilmedi.


## 8. Canlı Supabase MCP denetimi — 22.12.2026 (önceki aktarımları günceller)

Bu bölüm, doğru projeye doğrudan bağlanılarak PostgreSQL kataloglarından alınan güncel bulguları esas alır. Eski Bölüm 1'deki SQL Editor üzerinden kullanıcı tarafından aktarılan tablo adları kesin katalog envanteri değildi; aşağıdaki canlı envanter onların yerine geçer.

### Proje ve mevcut tablolar
- Proje: `Vizoramax-izle`, ref `yqctoazgjnlrnhlukfmj`, Frankfurt (`eu-central-1`), PostgreSQL 17, durum `ACTIVE_HEALTHY`.
- Aynı hesapta `VizoraMax short` adlı ikinci bir proje de var; ana entegrasyon hedefi olarak seçilmedi.
- Canlı projede ilk denetimde 10 public tablo vardı; ortak marka migration'ından sonra 11 oldu.
- Mevcut temel tablolar: `profiles`, `user_roles`, `series`, `episodes`, `subscriptions`, `payment_events`, `ad_campaigns`, `playback_events`, `watch_history`, `favorites`, `brand_partners`.
- Denetim anında bu tabloların her birinde 0 kayıt vardı.
- Tüm mevcut public tablolar için RLS etkin.

### Kritik şema uyumsuzlukları
- `profiles` tablosunda anahtar `id`; hedef başlangıç şemasında `user_id` bekleniyor.
- Canlı `series` tablosunda `producer_id` yok; hedef üretici modelinin bu ilişkiye ihtiyacı var.
- Canlı `episodes` tablosunda `video_object_path` var; hedef şema `video_asset_path` kullanıyor.
- Canlı VIP tablosu `subscriptions`; hedef başlangıç şeması `vip_memberships` bekliyor. Canlı tablo TRY para birimine ve `amount_try` alanına sabitlenmiş.
- Canlı `watch_history`, hedef `watch_progress` tablosuyla aynı değil.
- `producer_profiles`, `license_agreements`, `producer_ledger`, `audit_logs`, `ad_events` ve üretici gelir/ödeme tabloları mevcut değil.
- Bu nedenle `supabase/schema.sql` canlı veritabanına uygulanmamalı; mevcut tabloları hedef şemaya dönüştürmek için ayrı, kolon/constraint/policy bazlı uyarlama migration'ı gerekir.

### Yetkilendirme ve fonksiyonlar
- Canlı admin yardımcısı `app_private.is_admin()`; `public.is_admin()` mevcut değil.
- `app_private.is_admin()` gerçek oturum kullanıcısını `user_roles` tablosundaki admin rolüyle karşılaştırıyor. Fonksiyon SECURITY DEFINER ve boş search_path ile tanımlı.
- Canlı admin politikalarının çoğu yalnızca `app_private.is_admin()` kontrolü yapıyor; genel yönetici işlemlerinde AAL2/MFA şartı henüz tutarlı değil.
- Supabase Security Issues kontrolü denetim anında bulgu döndürmedi. Bu, uygulama düzeyinde MFA ve gerçek oturum testlerinin tamamlandığı anlamına gelmez.
- `migrations` listesi boş döndü; mevcut şema için Supabase migration geçmişi kayıtlı görünmüyor.
- Deploy edilmiş Edge Function yok.
- `storage.buckets` boş; henüz Storage bucket oluşturulmamış.

### Bu denetimde yapılan tek canlı şema değişikliği
- `public.brand_partners` tablosu eklendi.
- RLS etkin; iki politika doğrulandı: izinli ve aktif ortakların herkese açık okunması, admin yönetimi.
- Yönetici yazma politikası hem `app_private.is_admin()` hem de JWT `aal2` şartı istiyor.
- `updated_at` trigger'ı oluşturuldu.
- Tablo 0 kayıtla boş; hiçbir mevcut tabloya, kullanıcı kaydına veya içeriğe dokunulmadı.
- Güvenlik kontrolü yeniden çalıştırıldı ve bulgu dönmedi.
- GitHub dalındaki `20261222_partner_brand_carousel.sql` dosyası canlı fonksiyon adıyla uyumlu olacak şekilde düzeltildi. `main` dalı ve canlı arayüz değişmedi.

### Yeni karar / sonraki güvenli adım
Üretici ve gelir sistemini doğrudan eski hedef migration'larla uygulamak güvenli değil. Önce mevcut `series`, `episodes`, `subscriptions` ve `payment_events` yapısına göre bir uyarlama şeması tasarlanmalı. Özellikle `series.producer_id` ilişkisi, üretici sahipliği, lisans sözleşmesi, %60 platform / %40 içerik üreticisi hesaplama defteri, değiştirilemez finans kayıtları ve yönetici MFA/AAL2 tek bir tutarlı model olarak hazırlanmalı. Bu model önce ayrı Supabase test ortamında doğrulanmalı; canlıya geçişten önce yedek ve geri dönüş planı alınmalı.

**Canlı durum özeti:** Ortak marka tablosu eklendi ve doğrulandı. Üretici/gelir paylaşımı, özel medya depolama, Edge Function dağıtımı ve ana arayüz entegrasyonu henüz tamamlanmadı.


## 9. İçerik üreticisi temel altyapısı — 22.12.2026

Kullanıcının onayladığı sıraya göre ilk üretici temeli canlı `Vizoramax-izle` projesine uyarlanarak kuruldu. Migration: `20261222070000_producer_foundation_live_compatible.sql` (Supabase migration kaydı: `20261222040225`).

### Eklenen yapı
- `producer_profiles`: Auth kullanıcısına bağlı stüdyo/üretici profili; pending, active, suspended, rejected durumları; doğrulayan yönetici ve doğrulama zamanı alanları.
- `license_agreements`: yapım hakları, bölgeler, münhasırlık, sözleşme referansı, imza, dönem ve gelir paylaşımı oranları. Varsayılan oran platform %60 / içerik üreticisi %40; özel sözleşme oranı saklanabilir.
- `series.producer_id`: diziyi üretici profiline bağlayan nullable foreign key. Mevcut katalog kayıtları korunur.
- `series.content_type` ve `series.original_language` alanları eklendi.
- Dizi ve bölüm durumlarına `review` değeri eklendi; böylece daha önceki üretici portal RPC taslağının incelemeye gönderme akışı canlı kısıtlarla çelişmiyor.

### Güvenlik
- Her iki yeni tabloda RLS etkin.
- Üretici yalnızca kendi profilini ve kendi sözleşmelerini okuyabilir.
- Üretici profili açma/onaylama ve sözleşme yönetimi yalnızca admin + AAL2 MFA yetkisiyle yapılabilir.
- Üreticinin dizi ve bölüm kayıtlarını okuma politikaları eklendi; doğrudan yazma yetkisi verilmedi.
- Anon rolünün dizi/bölüm yazma ayrıcalıkları kaldırıldı; authenticated yazmaları mevcut admin RLS politikalarıyla sınırlı.

### Doğrulama
- `producer_profiles` ve `license_agreements` tabloları oluştu.
- İkisinde de RLS etkin.
- `series.producer_id` foreign key bağlantısı doğrulandı.
- Dizi ve bölüm durum kontrolleri `review` değerini kabul ediyor.
- Canlı Security Issues denetimi tamamlandı ve bulgu döndürmedi.
- Denetim anında producer_profiles, license_agreements, series ve episodes tablolarında 0 kayıt vardı. Mevcut içerik/kullanıcı verisi değiştirilmedi.

### Henüz tamamlanmadı
Üretici başvuru/onay arayüzü, güvenli RPC işlemleri, dosya yükleme, özel Storage bucket'ları, içerik inceleme/audit kayıtları ve gelir hesaplama defteri henüz kurulmadı. Eski RPC ve gelir migration'ları doğrudan uygulanmamalı; çünkü `public.is_admin()` gibi canlıda bulunmayan fonksiyon adlarına ve farklı kolonlara bağımlılar. Sonraki aşamada bunlar `app_private.is_admin()` ve canlı tablo adlarına göre tek tek uyarlanacak.


## 10. Üretici portal RPC işlemleri — 22.12.2026

Canlı şemaya uyarlanmış `20261222071000_producer_portal_rpcs_live.sql` migration'ı GitHub çalışma dalına kaydedildi ve Supabase'te `20261222040352` sürümüyle başarıyla uygulandı.

### Eklenen işlemler
- `producer_create_series`: yalnızca aktif üretici kendi taslak dizisini açabilir.
- `producer_update_series_draft`: yalnızca kendi taslak dizisini güncelleyebilir.
- `producer_create_episode`: yalnızca kendi taslak dizisine taslak bölüm ekleyebilir.
- `producer_update_episode_draft`: yalnızca kendi taslak bölümünü güncelleyebilir.
- `producer_submit_series_for_review`: en az bir video nesne yolu yüklenmiş taslak bölümü olan diziyi incelemeye gönderir.
- `producer_submit_episode_for_review`: video nesne yolu bulunan bölümü incelemeye gönderir.

Tüm fonksiyonlarda oturum doğrulaması, üretici sahipliği ve aktif hesap kontrolü bulunur. Fonksiyonlar `SECURITY DEFINER` ve boş `search_path` ile tanımlıdır. Anon/public EXECUTE yetkileri kaldırılmış; authenticated rolüne amaçlanan RPC erişimi verilmiştir. Fonksiyonlar doğrudan yayınlama yapmaz; yayın kararı admin tarafındadır.

### Canlı doğrulama ve sınırlama
- Altı fonksiyonun tamamı canlı veritabanında bulundu ve `SECURITY DEFINER` / boş search_path özellikleri doğrulandı.
- RLS politikaları yeni üretici ve sözleşme tablolarında etkin.
- Üretici, sözleşme, dizi ve bölüm kayıt sayıları denetim anında 0; test için sahte kullanıcı/içerik oluşturulmadı.
- Supabase Security Advisor, authenticated kullanıcıların bu altı SECURITY DEFINER RPC'yi çağırabilmesi nedeniyle altı uyarı üretti. Bu RPC'ler üretici portalının amaçlanan API yüzeyi olmakla birlikte uyarılar sıfırlandı diye sunulmamalı. Sonraki güvenlik aşamasında mümkünse özel şemaya taşıma veya dar kapsamlı güvenli RPC katmanı ve gerçek kullanıcı/rol testleriyle bu tasarım tekrar değerlendirilecek.
- Video Storage henüz kurulmadı. Bu nedenle gerçek video yükleme, signed URL üretimi ve üretici portalının uçtan uca testi henüz mümkün değil. İncelemeye gönderme fonksiyonları video object path gerektirir.

**Canlı değişiklik sınırı:** Bu aşamada yalnızca yeni RPC fonksiyonları eklendi. Mevcut kullanıcı, dizi, bölüm, ödeme ve abonelik kayıtlarına veri yazılmadı. Ana site ve `main` dalı değiştirilmedi.


## 11. Ortak bazlı gelir defteri ve hakediş altyapısı — 22.12.2026

Kullanıcının açık yetkisiyle gelir paylaşımı altyapısı canlı Supabase şemasına göre eklendi. GitHub çalışma dalına şu migration dosyası kaydedildi: `supabase/migrations/20261222080000_partner_revenue_ledger.sql` (commit `3a7447881b0b013e796a03c08c02cdcfce5c5a99`).

### Eklenen tablolar
- `producer_revenue_batches`: üretici/firma ve dönem bazında gelir mutabakatı; brüt gelir, iadeler/ters ibrazlar, doğrulanmış doğrudan ücretler, uygulanabilir dolaylı vergiler, dağıtılabilir gelir, platform ve üretici tutarları; taslak, mutabakat, onay, ödeme ve iptal durumları.
- `producer_revenue_items`: her gelir kalemini ilgili üretici, lisans sözleşmesi, dizi ve gelir kaynağına bağlar. Reklam, VIP havuzu, sponsorluk, lisans ve diğer kaynak türlerini ayırır. Sözleşme oranlarını gelir satırında sabitler.
- `producer_payouts`: onaylanmış hakedişten doğan ödeme kayıtlarını, durumunu ve harici ödeme referansını izler.

### Firma ayrımı ve finansal güvenlik
- Üç tabloda da RLS etkin.
- İçerik üreticisi yalnızca kendi `producer_profiles.user_id` hesabına bağlı satırları okuyabilir. Yönetici erişimi `app_private.is_admin()` ve AAL2 şartına bağlıdır.
- `authenticated` rolüne yalnızca SELECT yetkisi verildi; INSERT, UPDATE ve DELETE yetkileri yok. Finans kayıtları istemci tarafından değiştirilemez.
- Gelir kalemi eklenirken batch, üretici, dizi, para birimi ve sözleşme eşleşmesi kontrol edilir. Sözleşmedeki üretici/platform oranı ile gelir satırındaki oran aynı olmalıdır.
- Batch toplamları gelir kalemlerinden trigger ile hesaplanır.
- Onaylanmış/ödenmiş batch ve bunlara bağlı gelir kalemleri kilitlenir. Ödenmiş payout kaydı değiştirilemez.
- Payout tutarı onaylı üretici hakedişini aşamaz ve batch onaylanmadan ödeme kaydı oluşturulamaz.

### Canlı doğrulama
- Üç tablo canlı veritabanında mevcut.
- Üçünde de RLS etkin; authenticated için SELECT açık, INSERT/UPDATE/DELETE kapalı.
- Üç ayrı sahip-okuma politikası ve altı finansal koruma trigger'ı doğrulandı.
- Denetim anında batch, gelir kalemi, payout ve üretici profili kayıtları 0. Sahte finansal veri veya ödeme oluşturulmadı.

### Açık kalan işler ve dürüst durum
Bu aşama **finansal defter ve firma bazlı okuma güvenliğinin temelidir; çalışan kazanç paneli değildir**. Gerçek gelir tutarları henüz ödeme sağlayıcısı mutabakatı ve reklam sağlayıcısı raporlarıyla beslenmiyor. VIP gelirinin dizi/ortaklara dağıtım yöntemi, vergi/ücret kesintilerinin sözleşme ve ülkeye göre nasıl ele alınacağı, reklam gelirinin doğrulanmış gösterimlerden nasıl tahakkuk edeceği ayrıca tanımlanmalı. Üretici paneli, ortak firma giriş/başvuru ekranı, aylık/dizi bazlı rapor arayüzü, yönetici onay ekranı ve ödeme entegrasyonu henüz yapılmadı.

**Önemli güvenlik notu:** Security Advisor'da önceki altı üretici RPC'si için authenticated SECURITY DEFINER uyarısı devam ediyor. Yeni finansal tablolar bu uyarıları gidermiyor; uyarılar kapatılmış veya sistem tamamen güvenli ilan edilmiş değildir.

**Canlı değişiklik sınırı:** Finans tabloları, politikalar ve trigger'lar eklendi. Mevcut kullanıcı, dizi, bölüm, sözleşme, abonelik veya ödeme kayıtları değiştirilmedi. Ana site ve `main` dalı korunuyor.


## 12. Ortak paneli ve dizi izlenme görünümü — 22.12.2026

Kullanıcının yetkisiyle güvenli çalışma dalına bağımsız `partner-portal.html` ortak paneli eklendi. Ana `index.html` değiştirilmedi.

### Panel özellikleri
- Supabase Auth e-posta/şifre girişi ve çıkış.
- Oturum açan kullanıcının `producer_profiles.user_id` bağı üzerinden yalnızca kendi ortak profili.
- Profil etkin değilse bekleme/inceleme durumu; etkinse panelin açılması.
- Yalnızca kendi dizileri, durumları ve bölüm sayıları.
- Dizi bazında oynatma başlangıcı, bu ay oynatma başlangıcı, tamamlanan oynatma ve reklam olayları sayıları.
- Sözleşmeler, sözleşme paylaşım oranları ve bölge bilgileri.
- Hakediş dönemleri, dağıtılabilir gelir, ortak payı, ödeme kayıtları ve kaynak bazlı gelir kalemleri.
- Gerçek gelir kaydı yoksa tahmin üretmek yerine boş durum mesajı.

### İzlenme gizliliği
İlk denetimde güvenlik linter'ı SECURITY DEFINER görünümünü hata olarak işaretledi. Bu yaklaşım kaldırıldı. Yerine:
- `app_private.get_producer_series_view_stats()` fonksiyonu eklendi; SECURITY DEFINER uygulaması API'ye açık olmayan `app_private` şemasında kalır ve `auth.uid()` ile oturum sahibinin profiline bağlı dizileri filtreler.
- `public.producer_series_view_stats()` yalnızca SECURITY INVOKER sarmalayıcıdır ve toplulaştırılmış sayaçları döndürür.
- Ham playback event satırları için ortaklara yeni SELECT politikası verilmedi; izleyici kimliği veya ham izleme kayıtları panelden açılmaz.
- Güvenlik danışmanı yeniden çalıştırıldı: SECURITY DEFINER view hatası artık yok. Önceden bulunan altı üretici RPC uyarısı devam ediyor; yeni istatistik RPC'si için SECURITY DEFINER uyarısı eklenmedi.

### Canlı doğrulama sınırı
İstatistik fonksiyonu ve panel dosyası canlı şema ile uyumlu şekilde hazırlandı. Ancak mevcut veritabanında üretici profili, ortak dizisi ve playback event sayıları sıfır; bu nedenle gerçek bir ortak hesabıyla uçtan uca oturum testi ve gerçek izlenme sayısı doğrulaması henüz yapılamadı. Panelde gerçek kullanıcı oturumu ve veri olduğunda değerler görünür.

### Dosyalar
- `partner-portal.html`
- `supabase/migrations/20261222083000_partner_dashboard_view_stats.sql`

Her iki dosya `jarvis/platform-integration-audit` dalında. Ana dal ve canlı site değiştirilmedi.


## 13. Ortak hesabı oluşturma, e-posta doğrulama ve başvuru — 22.12.2026

Kullanıcının devam talebi kapsamında ortak portalına kendi kendine hesap oluşturma ve stüdyo başvurusu akışı eklendi.

### Akış
- Mevcut ortak girişi korunur; yeni kullanıcı “Ortak hesabı oluştur” ile e-posta/şifre kaydı başlatabilir.
- Supabase Auth `signUp` kullanılır; e-posta doğrulama bağlantısı gönderilir. İstemci tarafında yalnızca publishable key kullanılır.
- E-posta doğrulamasından sonra kullanıcı giriş yapar ve stüdyo/marka adı, yasal ad, telefon, web sitesi ve kısa tanıtım ile başvuru gönderir.
- Başvuru `pending` durumunda kaydedilir. Ortak profili otomatik etkinleştirilmez; yönetici incelemesi ve ayrı ortak profili oluşturma/etkinleştirme adımı gerekir.
- Başvuru sahibi yalnızca kendi başvurusunu okuyabilir. Kendi hesabı adına başvuru dışında durum veya inceleme alanlarını değiştiremez.
- Yönetici inceleme erişimi `app_private.is_admin()` ve MFA AAL2 koşuluyla sınırlandırılır.

### Veritabanı ve doğrulama
- `public.partner_applications` tablosu canlı Supabase projesine eklendi.
- RLS etkin; üç politika doğrulandı: başvuru sahibinin kendi kaydını okuması, kendi kullanıcı kimliğiyle yalnızca bekleyen başvuru oluşturması ve MFA AAL2 yöneticisinin inceleme yetkisi.
- `authenticated` için SELECT, INSERT ve UPDATE yetkileri verildi; UPDATE yalnızca yönetici RLS politikasından geçebilir. DELETE yetkisi verilmedi.
- Canlı tabloda şu an 0 başvuru var; gerçek e-posta adresiyle kayıt/doğrulama testi henüz yapılmadı.
- Portalın JavaScript modülü sözdizimi kontrol edildi; eksik DOM kimliği veya yinelenen HTML kimliği bulunmadı.

### Kalan canlı doğrulama
Supabase Auth e-posta doğrulama ayarının açık olduğu ve kullanılan site kök adresinin Auth Redirect URL allowlist'inde bulunduğu Dashboard üzerinden ayrıca doğrulanmalıdır. Gerçek e-posta hesabı olmadan e-posta teslimi ve dönüş bağlantısı uçtan uca test edilmiş sayılmaz. Başvuru onayı için yönetici inceleme ekranı da sonraki adımdır.

### Dosyalar
- `partner-portal.html`
- `supabase/migrations/20261222041609_partner_applications_signup.sql`
- `supabase/migrations/20261222041647_partner_applications_admin_review_grant.sql`

Bu dosyalar `jarvis/platform-integration-audit` dalındadır. `main` dalı ve canlı web sitesi dağıtımı değiştirilmemiştir.


## 14. Yönetici ortak başvuru inceleme ekranı — 22.12.2026

- `admin-partners.html` eklendi. Yönetici e-posta/şifre girişi ve TOTP tabanlı MFA AAL2 doğrulaması olmadan başvuru listesi açılmaz.
- Liste yalnızca bekleyen / incelemedeki başvuruları getirir. Stüdyo bilgileri, iletişim bilgileri ve başvuru açıklaması gösterilir.
- Onay ve ret işlemlerinde yönetici notu eklenebilir. Ret, başvuru kaydını silmez; sonuç ve inceleme bilgileri korunur.
- Onay, tek bir PostgreSQL fonksiyon çağrısıyla ve aynı veritabanı işlemi içinde yapılır: başvuru satırı kilitlenir, yalnızca bekleyen başvuru kabul edilir, etkin `producer_profiles` kaydı oluşturulur, başvuru `approved` yapılır. İşlemde hata olursa tüm değişiklik geri alınır.
- İşlem fonksiyonu `auth.uid()`, `app_private.is_admin()` ve JWT AAL2 kontrolü yapar. `EXECUTE` yalnızca `authenticated` rolüne verildi; `anon` ve `PUBLIC` için kapalıdır. Fonksiyonun `SECURITY DEFINER` kullanımı, iki tabloyu atomik güncelleme ihtiyacından kaynaklanır ve yönetici/MFA denetimleri fonksiyon içinde zorunludur.
- Canlı veritabanında fonksiyonun varlığı ve yetkileri kontrol edildi: anon EXECUTE yok, authenticated EXECUTE var. Yönetici olmayan kullanıcıyla gerçek API denemesi yapılmadı; şu anda başvuru ve kullanıcı sayısı sıfır.
- Yönetici ekranı JavaScript sözdizimi kontrolünden geçti; yinelenen HTML kimliği ve eksik DOM referansı bulunmadı.

### Dosyalar
- `admin-partners.html`
- `supabase/migrations/20261222070100_admin_review_partner_application.sql`

Ekran henüz canlıya dağıtılmadı; yönetici hesabı ve TOTP ile uçtan uca test bekliyor.
