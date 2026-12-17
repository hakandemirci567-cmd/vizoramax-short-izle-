# VizoraMax Short — Teknik Altyapı Yol Haritası

Bu belge, mevcut statik ön yüzün gerçek bir yayın platformuna dönüştürülmesi için karar ve uygulama planıdır. Bu dosya tek başına herhangi bir sunucu, üyelik, ödeme veya video hizmetini etkinleştirmez.

## 1. Mevcut durum

- `index.html` tarayıcıda çalışan bir ön yüz prototipidir.
- Katalog, favoriler ve izleme geçmişi şu anda `localStorage` içinde tutulur; başka cihazlarla senkronize olmaz.
- İçerik yönetimi ekranı yerel önizlemedir; güvenli yönetici paneli değildir.
- Video oynatıcı, doğrudan erişilebilir video URL'si verilirse tarayıcıda oynatmayı dener. Video barındırma, dönüştürme, erişim yetkisi ve CDN altyapısı bağlı değildir.
- Üyelik, VIP tahsilatı, reklam ağı, yapımcı hesabı ve gelir paylaşımı henüz etkin değildir.

## 2. Önerilen ilk mimari

### Web ön yüzü
- Mevcut marka, tasarım dili ve mobil deneyim korunur.
- Arayüz, doğrudan veritabanına yönetici yetkisiyle erişmez.
- Üyelik ve içerik işlemleri kimliği doğrulanmış oturum üzerinden yapılır.

### Kimlik doğrulama ve veritabanı
- İlk teknik prototip için Supabase değerlendirilebilir: PostgreSQL, e-posta/parola kimlik doğrulaması ve satır düzeyinde güvenlik (RLS) tek hizmette sunulur.
- Geliştirme aşamasında ücretsiz katman kullanılabilir; ücretsiz projeler bir haftalık düşük etkinlikten sonra duraklatılabilir ve üretim için otomatik yedekleme sunulmaz. Bu nedenle ücretsiz katman kalıcı üretim altyapısı olarak varsayılmamalıdır.
- Üretime geçmeden önce yedekleme, erişim, veri aktarımı, hizmet sürekliliği, maliyet ve Türkiye'deki veri koruma yükümlülükleri ayrıca değerlendirilir.
- Firebase Spark ücretsiz başlangıç alternatifi olarak karşılaştırılabilir; ancak bazı hizmetlerde kota aşılınca kullanım sonraki döneme kadar durabilir. Bu davranış izleme platformu için ayrıca risk değerlendirmesi gerektirir.

## 3. İlk veri modeli

- `profiles`: kullanıcı profili ve hesap durumu
- `roles`: izleyici, yapımcı, editör ve yönetici rolleri
- `series`: dizi bilgileri, yayın durumu, dil ve kategori
- `episodes`: bölüm sırası, video varlığı, süre ve yayın durumu
- `media_assets`: video, afiş ve altyazı varlıklarının sağlayıcı kimlikleri
- `favorites`: kullanıcı-dizi ilişkisi
- `watch_progress`: kullanıcı, bölüm, izleme konumu ve son izleme zamanı
- `producer_profiles`: yapımcı bilgileri ve doğrulama durumu
- `license_agreements`: içerik lisansı, bölge, süre, haklar ve sözleşme referansı
- `ad_events`: doğrulanmış reklam gösterim kayıtları
- `vip_memberships`: sağlayıcıdan doğrulanan üyelik ve dönem bilgisi
- `producer_ledger`: yapımcı gelir tahakkukları, kesintiler, düzeltmeler ve ödeme kayıtları
- `audit_logs`: yönetim işlemlerinin değiştirilemez denetim izi

## 4. Güvenlik kuralları

1. Yönetici ve servis anahtarları tarayıcı koduna kesinlikle konulmaz.
2. Tüm kullanıcıya açık tablolarda RLS etkinleştirilir; açıkça izin verilmeyen erişim reddedilir.
3. Kullanıcı yalnızca kendi profilini, favorilerini ve izleme ilerlemesini görebilir/değiştirebilir.
4. Yapımcı yalnızca kendisine atanmış içerik ve raporları görebilir.
5. İçerik yayınlama, sözleşme, gelir düzeltme ve ödeme onayı yalnızca yetkili sunucu tarafı işlemleriyle yapılır.
6. Ödeme sonucu tarayıcıdan gelen başarı mesajına göre değil, ödeme sağlayıcısının imzalı sunucu bildirimiyle doğrulanır.
7. Her yönetici işlemi kullanıcı, zaman, işlem ve önce/sonra değerleriyle denetlenir.
8. Gizli anahtarlar GitHub deposuna veya istemci dosyalarına yazılmaz.

## 5. Video ve yayın

- Video dosyaları GitHub deposunda veya web sitesinin statik dosyalarında tutulmaz.
- Kısa diziler için adaptif yayın, farklı çözünürlükler, altyazı, erişim kontrolü ve CDN sunan bir video hizmeti gerekir.
- Cloudflare Stream teknik adaydır; depolanan video dakikası ve izletilen dakika üzerinden ücretlendirilir. Bu nedenle içerik süresi ve izlenme senaryosu hesaplanmadan ücretli kullanım başlatılmaz.
- Her bölümün video kimliği, erişim politikası, dil/altyazı bilgisi ve yayın durumu veritabanında saklanır.

## 6. Uygulama sırası

1. Kimlik doğrulama ve rol modeli.
2. Veritabanı tabloları, RLS politikaları ve denetim kayıtları.
3. Güvenli yönetici paneli: dizi, bölüm, afiş, altyazı ve yayın durumu.
4. Video sağlayıcısı entegrasyonu ve oynatma yetkisi.
5. İzleme ilerlemesi, favoriler ve hesaplar arası senkronizasyon.
6. Yapımcı paneli, lisans kayıtları ve raporlama.
7. Reklam ölçümü ve doğrulaması.
8. VIP ödeme entegrasyonu ve sunucu tarafı üyelik doğrulaması.
9. Gelir paylaşımı, mutabakat ve ödeme kayıtları.
10. Güvenlik testi, yedekleme, yük testi ve yayına hazırlık.

## 7. Yayına çıkış koşulları

- Güvenlik kuralları ve yetki testleri geçmeden gerçek kullanıcı verisi alınmaz.
- Ödeme ve reklam gelirleri gerçek sağlayıcı kayıtlarıyla mutabık olmadan yapımcıya ödeme hesaplanmaz.
- Lisans ve yayın hakları doğrulanmadan içerik yayınlanmaz.
- Ücretsiz geliştirme kotası, gerçek izleyici trafiği için yeterli kabul edilmez.
- Alan adı, barındırma, video, e-posta, ödeme, yedekleme ve vergi/muhasebe maliyetleri birlikte hesaplanır.

## 8. Karar durumu

Supabase, geliştirme prototipi için ilk değerlendirilecek adaydır; henüz kullanıcı hesabına bağlanmamış ve kesin üretim sağlayıcısı olarak seçilmemiştir. Video hizmeti, ödeme sağlayıcısı ve canlıya geçiş kararı ayrıca verilecektir. Hiçbir ücretli hizmet kullanıcı onayı olmadan etkinleştirilmez.
