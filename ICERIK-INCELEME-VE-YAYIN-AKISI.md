# VizoraMax Short — İçerik inceleme ve yayın akışı

## Amaç
Yapımcı içeriğinin doğrudan izleyici kataloğuna çıkmasını önlemek; inceleme, yayın ve arşiv adımlarını izlenebilir hale getirmek.

## İçerik yaşam döngüsü
- **Taslak (draft):** Yapımcı veya içerik ekibi hazırlık yapar. İzleyici kataloğunda görünmez.
- **İncelemede (review):** İçerik inceleme kuyruğuna girer. Yayınlanmış sayılmaz.
- **Yayında (published):** Yalnızca yetkili yönetici işlemiyle görünür olur. Seri ve bölüm yayın durumları birlikte kontrol edilmelidir.
- **Arşiv (archived):** Katalogdan kaldırılır; geçmiş kayıtları ve finansal bağlantıları korunur.

## Yönetim paneli modülleri
1. **İnceleme kuyruğu:** Bekleyen diziler ve bölümler; gönderim zamanı, yapımcı/stüdyo, dil, bölüm sayısı ve eksik alanlar.
2. **İçerik ayrıntısı:** Afiş, özet, bölüm listesi, süre, altyazı bilgisi, video varlık yolu ve lisans sözleşmesi durumu.
3. **Karar ve işlem geçmişi:** İnceleme yapan yetkili, eski/yeni durum ve zaman damgası. İleride gerekçeli “düzeltme iste” ve “reddet” kararları ayrı karar kodlarıyla eklenecek.
4. **Yayın kontrolü:** Aktif lisans ve bölümlerin hazır olması gibi yayın ön koşulları doğrulanmadan yayın yapılmamalı.
5. **Arşiv ve geri alma:** Yetki kontrollü, denetim kaydı bırakan işlemler.

## Güvenlik kuralları
- Yapımcılar içerik gönderme ve kendi içeriklerini görme yetkisi alabilir; yayınlama yetkisi alamaz.
- Yayınlama ve arşivleme yalnızca MFA doğrulamalı yönetici oturumuyla sunucu tarafında yapılır.
- Tarayıcıdan doğrudan tablo yazımı açılmaz. Yönetici işlemleri doğrulanmış sunucu fonksiyonlarından geçer.
- İnceleme geçmişi istemci tarafından eklenemez, değiştirilemez veya silinemez.
- Video dosyaları herkese açık depoda tutulmaz; oynatma erişimi ayrıca imzalı ve süreli URL ile verilir.
- Her işlemde kullanıcı, zaman, hedef içerik ve önceki/yeni durum kaydedilir.

## Bu aşamada depoya eklenen
`supabase/migrations/20261219_content_review_history.sql` dosyası, seri ve bölüm durum değişikliklerini tetikleyiciyle `content_review_events` tablosuna kaydeder. Yönetici bu geçmişi okuyabilir; normal kullanıcı/yapımcı istemcisi geçmişi değiştiremez.

## Henüz yapılmayanlar
- Migration Supabase projesine uygulanmadı.
- İnceleme kuyruğu arayüzü henüz canlı veriye bağlı değil.
- Yapımcı içerik yükleme API'si, video depolama, lisans doğrulaması ve yayınlama sunucu fonksiyonu henüz kurulmadı.
- “Reddet” ve “düzeltme iste” için gerekçeli karar ekranı, ayrı karar tablosu/işlemiyle sonraki aşamada tamamlanacak.

## Kabul testleri
- Taslak → incelemede, incelemede → yayında, incelemede → taslak ve arşiv geçişleri geçmişe yazılmalı.
- Aynı durum tekrar kaydedilirse gereksiz geçmiş kaydı oluşmamalı.
- Anonim ve normal kullanıcı geçmiş tablosuna yazamamalı.
- MFA'sız yönetici oturumu yönetici geçmişini okuyamamalı (yönetici fonksiyonunun MFA şartı etkinleştirildiğinde).
- Seri veya bölüm silinse bile inceleme geçmişi satırı, hedef kimliği ve durum metaverisini korumalı.
