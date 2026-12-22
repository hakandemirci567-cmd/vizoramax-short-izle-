# VizoraMax Short — Supabase kurulum sırası ve kontrol listesi

Bu dosya, mevcut GitHub SQL dosyalarının **elle SQL Editor üzerinden** uygulanacağı sırayı tanımlar. Dosyaların GitHub'da bulunması Supabase'i değiştirmez.

## Ön koşullar
- Doğru proje: daha önce açılmış `VizoraMax-izle` (Frankfurt).
- Uygulama öncesinde Supabase yedeği alınmalı. Projede gerçek veri varsa doğrudan çalıştırılmamalı; önce şema ve mevcut tablolar kontrol edilmeli.
- İlk kurulum yeni/boş veritabanı içindir. `supabase/schema.sql` tekrar tekrar çalıştırılacak bir migration değildir.
- Her dosya ayrı ayrı SQL Editor'de çalıştırılmalı; başarılı sonuç görülmeden sonraki dosyaya geçilmemeli.
- Hata alınırsa sonraki SQL'e geçilmemeli. Hata metni kaydedilip düzeltilmeli.

## Uygulama sırası

1. `supabase/schema.sql` — temel tablolar, RLS ve sahiplik fonksiyonları.
2. `supabase/migrations/20261219_producer_revenue_share.sql` — aylık 60/40 gelir hesaplama tabloları.
3. `supabase/migrations/20261219_series_revenue_and_payouts.sql` — dizi bazlı gelir kalemleri ve ödeme kayıtları.
4. `supabase/migrations/20261219_admin_mfa_finance_security.sql` — finansal tablolarda istemci yazma engeli ve yönetici MFA (AAL2) zorunluluğu.
5. `supabase/migrations/20261219_content_review_history.sql` — dizi/bölüm inceleme geçmişi ve tetikleyicileri.
6. `supabase/migrations/20261219_producer_portal_rpcs.sql` — yapımcıların taslak oluşturma ve incelemeye gönderme RPC işlemleri.
7. `supabase/migrations/20261219_producer_rpc_input_hardening.sql` — keyfî afiş yolu girişini engelleme ve slug doğrulamasını sıkılaştırma.
8. `supabase/migrations/20261219_private_media_storage.sql` — özel video/afiş bucket'ları ve Storage RLS.
9. `supabase/migrations/20261219_allow_new_episodes_on_published_series.sql` — yayındaki diziye yeni taslak bölüm ekleme desteği.
10. `supabase/migrations/20261219_media_attachment_and_submission_checks.sql` — yüklenen gerçek dosyayı bölüm/dizi kaydına bağlama, eksik videosu olan içeriğin incelemeye gönderilmesini engelleme ve inceleme geçmişi tablo adı düzeltmesi.
11. `supabase/migrations/20261219_financial_integrity_guards.sql` — gelir kaleminin doğru yapımcı/dizi/partiye bağlanmasını ve toplam ödemelerin onaylı yapımcı alacağını aşmamasını denetleme.
12. `supabase/migrations/20261219_financial_approval_lock.sql` — onaylanan gelir hesaplarını, gelir kalemlerini ve tamamlanmış ödemeleri geriye dönük değişikliğe karşı kilitleme.
13. `supabase/migrations/20261222_partner_brand_carousel.sql` — yalnızca aktif ortaklık ve marka kullanım izni doğrulanmış ortakları ana sayfa bandında yayımlama.

**Sıra önemlidir.** Özellikle MFA migration'ı gelir tabloları oluşturulduktan sonra çalıştırılmalıdır; aksi halde hedef tablolar bulunamadığı için hata verir.

## İlk kurulum sonrası doğrulama
- Tablolar: `profiles`, `producer_profiles`, `series`, `episodes`, finans tabloları ve `content_review_events`.
- Storage: `vizoramax-private-videos` ve `vizoramax-private-covers` bucket'ları private olmalı.
- RLS: tüm ilgili tablolar ve `storage.objects` politikaları etkin olmalı.
- `is_admin()` interaktif yönetici için JWT rolü yanında `aal2` MFA seviyesini aramalı.
- Anonim kullanıcı özel bucket dosyalarını okuyamamalı.
- Yapımcı başka bir yapımcının dizi/bölüm kaydına dosya bağlayamamalı.
- Videosu Storage'da gerçekten bulunmayan bölüm incelemeye gönderilememeli.

## Edge Function dağıtım sırası
SQL'ler başarılı olduktan sonra:
1. `create-media-upload`
2. `get-playback-url`

Her iki function için Supabase URL, anon key ve service role key Supabase'in güvenli function secrets alanında bulunmalıdır. Service role key GitHub'a veya web/mobil istemciye yazılmaz. `ALLOWED_ORIGINS` değeri web alan adlarının tam origin'leriyle (ör. `https://www.ornekalanadi.com`) noktalı virgülle ayrılarak girilir. Gerçek alan adı henüz bağlanmadıysa testte geçici test origin'i kullanılır.

## Önemli CLI notu
Mevcut migration dosyalarının adları aynı gün önekiyle başlıyor ve benzersiz 14 haneli Supabase migration sürüm numaraları olarak düzenlenmemiştir. Bu nedenle bu liste **SQL Editor'de belirtilen sırayla manuel uygulama** içindir. Supabase CLI migration akışına geçmeden önce dosya adları benzersiz timestamp'lerle yeniden düzenlenmeli ve migration history kontrollü biçimde oluşturulmalıdır.

## Canlıya geçiş kapısı
Bu kurulum tek başına platformu canlıya hazır yapmaz. Önce test yapımcı hesabı, test izleyici hesabı, MFA, upload, playback, yayın onayı, yedekleme ve log testleri tamamlanır. Ödeme sağlayıcısı, VIP erişim/ülke fiyatlandırması, reklam olay doğrulaması, video transcode/HLS ve CDN henüz ayrı entegrasyon aşamalarıdır.

## Migration geçmişi için önemli uyarı

22.12.2026 tarihli canlı Supabase projesinin migration geçmişinde şu anda 12 adet kayıtlı sürüm bulunuyor: `20261222040018` ile `20261222042917` arasındaki ortaklık, üretici, MFA/RLS ve özel medya kurulumları. Depodaki bu 12 sürümün dosya adları canlı geçmişle eşleştirildi.

Buna ek olarak:
- `20261219_*.sql` biçiminde 11 eski dosya var. Hepsi aynı 8 haneli sürüm önekini kullanıyor ve canlı Supabase migration geçmişinde ayrı kayıtları bulunmuyor. Bazılarında tekrar çalıştırıldığında çakışabilecek `CREATE POLICY` ifadeleri var.
- `20261222080000_partner_revenue_ledger.sql` ve `20261222083000_partner_dashboard_view_stats.sql` dosyaları canlı migration geçmişinde kayıtlı değil; buna rağmen ilgili tablolar ve istatistik fonksiyonu canlı veritabanında mevcut.

**Bu nedenle migration geçmişi uzlaştırılmadan `supabase db push` veya otomatik migration dağıtımı yapılmamalıdır.** Eski dosyalar tarihsel kurulum kaynağı olarak korunuyor; temiz staging kurulumu için önce tekil sürümlü bir baseline ve canlı geçmişle uyumlu migration planı hazırlanmalıdır. Bu uyarı canlı veritabanında herhangi bir değişiklik yapıldığı anlamına gelmez.
