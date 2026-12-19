# VizoraMax Short — finansal kayıt bütünlüğü ve onay kilitleri

## Amaç
Bu kontroller, aylık yapımcı gelir raporlarının onaylandıktan sonra sessizce değiştirilmesini ve tamamlanmış ödemelerin geriye dönük değiştirilmesini önlemek için tasarlanmıştır.

## Onaylanmış gelir raporu
- Durumu `approved`, `paid` veya `void` olan gelir batch'lerinin yapımcı, dönem, para birimi, brüt gelir, iade/chargeback, doğrulanmış doğrudan ücret, uygulanabilir dolaylı vergi, uygun gelir, paylaşım oranları ve taraf tutarları değiştirilemez.
- Onaylanmış batch'e yeni gelir kalemi eklenemez; mevcut gelir kalemi güncellenemez, silinemez veya başka batch'e taşınamaz.
- Ödeme durumu ve onay/ödeme zamanları gibi operasyonel alanlar, finansal hesap alanlarından ayrı tutulur.

## Tamamlanmış ödemeler
- `paid` durumundaki ödeme kaydının yapımcı, batch, tutar, para birimi, ödeme sağlayıcısı, dış ödeme referansı ve ödeme zamanı değiştirilemez.
- Tamamlanmış ödeme tekrar bekleyen/işlemde durumuna döndürülemez.
- Bir batch için ayrılan başarısız/iptal edilmemiş ödemelerin toplamı, yapımcıya ayrılmış batch tutarını aşamaz.

## Uygulama
Bu kurallar `supabase/migrations/20261219_financial_approval_lock.sql` içinde trigger kontrolleri olarak tanımlanmıştır. Migration, `SUPABASE-KURULUM-SIRASI.md` dosyasındaki 12. adımdır.

## Sınırlar
- Bu kontroller SQL dosyası olarak hazırlanmıştır; Supabase projesinde henüz çalıştırılmamıştır.
- Gerçek ödeme transferi başlatmaz. Ödeme sağlayıcısı entegrasyonu, webhook doğrulaması, idempotency ve mutabakat ayrıca geliştirilip test edilmelidir.
- Onay/ödeme işlemlerini çalıştıracak güvenilir sunucu süreci ve değiştirilemez denetim izi ayrıca tamamlanmalıdır.
- Vergi sınıflandırması ve kesintiler, ülke ve sözleşme koşullarına göre mali müşavir/hukuk danışmanı ile netleştirilmelidir.
