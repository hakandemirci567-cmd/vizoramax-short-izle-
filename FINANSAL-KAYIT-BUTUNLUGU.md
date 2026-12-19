# VizoraMax Short — finansal kayıt bütünlüğü

Bu migration, finans tablolarına yalnızca güvenilir sunucu süreçlerinin yazması ilkesine ek bir koruma katmanı getirir. Amaç, backend tarafında yanlış eşleştirme veya fazla ödeme yapılmasını veritabanı seviyesinde durdurmaktır.

## Gelir kalemleri

Her `producer_revenue_items` satırında:
- Gelir partisindeki yapımcı kimliğiyle aynı yapımcı kullanılmalıdır.
- Para birimi, bağlı olduğu aylık partinin para birimiyle aynı olmalıdır.
- Diziye bağlı bir gelir kalemiyse dizi aynı yapımcıya ait olmalıdır.

## Yapımcı ödemeleri

Her `producer_payouts` kaydında:
- Yapımcı ve para birimi, bağlı olduğu gelir partisiyle eşleşmelidir.
- Parti `approved` veya `paid` durumunda olmalıdır.
- `pending`, `approved`, `processing` ve `paid` kayıtların toplamı, partideki yapımcı alacağını aşamaz.
- Eşzamanlı ödeme kayıtlarında aynı parti satırı kilitlenerek toplamın yarış koşuluyla aşılması önlenir.
- Sonradan parti tutarı düşürülerek mevcut ödeme rezervasyonlarının aşılması engellenir; bağlı gelir/ödeme kayıtları varken yapımcı veya para birimi değiştirilemez.
- `failed` ve `cancelled` kayıtlar ayrılmış ödeme tutarına dahil edilmez.

## Sınırlar

Bu kontroller, ödeme kuruluşuna para göndermez ve muhasebe/vergi hesabı yapmaz. Ödeme talimatı, banka/ödeme sağlayıcısı doğrulaması, webhook imzası, dönem mutabakatı ve denetim kaydı ayrıca güvenilir sunucu iş akışında tamamlanmalıdır. SQL migration gerçek Supabase projesinde test edilmeden üretim güvenliği kanıtlanmış sayılmaz.
