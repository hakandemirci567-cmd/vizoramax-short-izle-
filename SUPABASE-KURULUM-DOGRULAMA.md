# Supabase kurulum doğrulama sorguları

SQL Editor'de tüm kurulum dosyaları başarıyla tamamlandıktan sonra `supabase/verify_installation.sql` dosyasını çalıştır.

Bu dosya yalnızca SELECT sorgularından oluşur; tablo, politika, kullanıcı veya dosya değiştirmez.

## Beklenen sonuçlar
- Listelenen bütün temel ve finans tabloları görünür; RLS etkin olmalıdır.
- İki medya bucket'ı da listelenir ve `public = false) olmalıdır.
- Producer RPC'leri authenticated için çalıştırılabilir; anon için çalıştırma izni olmamalıdır.
- `is_admin()` tanımında yönetici rolüyle birlikte MFA AAL2 kontrolü bulunmalıdır.
- `content_review_events.entity_type` yalnızca `series` ve `episode` değerlerini kabul etmelidir.

## Önemli
SQL Editor sonuçlarında eksik tablo, eksik bucket, açık anonim erişim veya beklenmeyen fonksiyon izni görülürse uygulama bağlantısı yapılmaz. Önce hata giderilir. Bu kontrol tek başına tüm güvenlik testlerinin yerine geçmez; ayrıca iki ayrı kullanıcıyla (yapımcı ve izleyici) erişim testleri yapılmalıdır.
