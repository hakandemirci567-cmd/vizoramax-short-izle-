# Supabase başlangıç dosyaları

Bu klasör, VizoraMax Short için gerçek üyelik ve yönetim altyapısına geçişte kullanılacak **taslak veritabanı başlangıcıdır**. Henüz bir Supabase projesine bağlanmamıştır; canlı kullanıcı, ödeme veya video verisi tutmaz.

## Dosyalar

- `schema.sql`: temel tablolar, indeksler, yardımcı yetki fonksiyonları ve Row Level Security (RLS) politikaları.
- `migrations/202612190008_member_cloud_sync.sql`: hesap profili, Listem ve bölüm izleme ilerlemesi için kullanıcıya özel bulut senkronizasyon tabloları ve RLS politikaları. Bu migration, temel `schema.sql` ve katalog tabloları kurulduktan sonra uygulanmalıdır.

## Şemadaki temel alanlar

- Kullanıcı profilleri ve yapımcı profilleri
- Dizi ve bölüm kataloğu
- Favoriler ve izleme ilerlemesi
- Lisans sözleşmesi kayıtları
- VIP üyelik kayıtları
- Reklam olayları
- Yapımcı gelir defteri
- Yönetici denetim kayıtları

## Güvenlik yaklaşımı

1. RLS tüm uygulama tablolarında etkinleştirilmiştir.
2. Kullanıcı kendi profilini, favorilerini ve izleme ilerlemesini yönetebilir.
3. Ziyaretçiler yalnızca yayımlanmış katalog içeriğini okuyabilir.
4. Yapımcılar yalnızca kendilerine ait içerik, sözleşme ve gelir kayıtlarını okuyabilir.
5. Yapımcıların içerik oluşturma/yayımlama işlemleri bu ilk sürümde istemciye açılmamıştır. Bunlar daha sonra sunucu tarafı doğrulamayla eklenecektir.
6. VIP üyelikleri ödeme sağlayıcısı webhook'u veya güvenilir sunucu tarafından güncellenmelidir.
7. Reklam olayları, gelir defteri ve denetim kayıtları istemciden yazılamaz.
8. Yönetici yetkisi JWT içindeki güvenilir `app_metadata.role` alanından okunur. Bu alan kullanıcı tarafından değiştirilememeli; yalnızca güvenli yönetici süreciyle atanmalıdır.
9. Supabase `service_role` anahtarı hiçbir zaman web sayfasına, mobil uygulamaya veya herkese açık depoya konulmamalıdır.


## Yapımcı paneli

- Üye girişi yapan kullanıcı, yalnızca kendi `producer_profiles` kaydını Supabase Auth oturumuyla sorgulayabilir. Kullanıcı tarafından düzenlenebilir metadata alanları yapımcı yetkisi olarak kullanılmaz.
- Yalnızca `active` durumundaki yapımcı profilleri panel içeriğini açabilir. `pending` ve `suspended` hesaplar panel verilerini göremez.
- Panel, yapımcıya ait dizileri/bölümleri, lisans sözleşmelerini ve gelir defteri satırlarını oturum açmış Supabase istemcisiyle okur. Erişim, temel şemadaki sahiplik odaklı RLS politikalarıyla sınırlandırılır; service-role anahtarı tarayıcıya verilmez.
- Gelir defteri satırları tür ve durumlarıyla ayrı ayrı gösterilir. Reklam payı, VIP payı, düzeltme ve ödeme satırları tek toplam kazanç gibi birleştirilmez.
- Standart ticari politika hedefi %60 platform / %40 yapımcıdır. Her imzalı sözleşmedeki `revenue_share_percent` alanı ilgili yapımcı oranı için esas alınacaktır. Bu aşamada otomatik aylık gelir hesaplama, vergi/komisyon matrahı, 60/40 dağıtım, dönem kapatma, onay veya ödeme işlemi uygulanmamıştır.
- Hesap değişimi ve çıkışta yapımcı paneli verileri bellekten temizlenir.


## Henüz yapılmayanlar

- Supabase projesi oluşturulmadı veya bağlanmadı.
- Kimlik doğrulama ekranları Supabase Auth istemcisine hazırlandı; proje URL'si ve herkese açık anahtar henüz yapılandırılmadı.
- Bulut profil/Listem/izleme ilerlemesi kod bağlantısı eklendi; migration 008 gerçek Supabase projesinde henüz uygulanıp test edilmedi.
- Video depolama/akış servisi bağlanmadı.
- Ödeme sağlayıcısı, reklam ağı ve webhook'lar bağlanmadı.
- Yapımcı raporlama ve ödeme hesaplama servisleri yazılmadı.
- Şema gerçek bir Supabase/PostgreSQL ortamında çalıştırılarak test edilmedi.

## Uygulama öncesi zorunlu kontroller

- Önce ayrı bir geliştirme projesinde çalıştırılmalı.
- SQL, Supabase SQL Editor veya yerel PostgreSQL ortamında test edilmeli.
- RLS politikaları anonim, normal kullanıcı, yapımcı ve yönetici rolleriyle ayrı ayrı sınanmalı.
- Yönetici rolü atama, dosya erişimi, ödeme webhook doğrulaması ve gelir defteri işlemleri sunucu tarafında uygulanmalı.
- Canlıya geçmeden önce yedekleme, izleme, oran sınırlama, hata kayıtları ve güvenlik incelemesi tamamlanmalı.

**Önemli:** Bu dosyalar mimari hazırlıktır; tek başına çalışan bir üyelik sistemi veya ödeme altyapısı oluşturmaz.

## Yapımcı ve stüdyo yönetimi

- Yönetici panelindeki Yapımcı / stüdyo hesabı formu, önceden Supabase Auth üzerinden kayıt olmuş bir üyenin UUID bilgisini kullanarak yapımcı profili oluşturur veya günceller.
- Yeni hesap varsayılan olarak `pending` durumundadır. Yalnızca `active` durumundaki yapımcılar dizi kayıtlarına atanabilir. Askıya alınan hesaplar yeni dizi atamasında kullanılamaz.
- Dizi formundaki içerik sahibi alanı aktif yapımcıyı seçer; atama sunucuda tekrar doğrulanır.
- Yapımcı profili oluşturma/güncelleme ve dizi atama işlemleri yalnızca yönetici Edge Function'ı üzerinden yapılır. Tarayıcıya service-role anahtarı verilmez.
- Yapımcı kullanıcısının UUID bilgisi Supabase Auth kullanıcı kaydından güvenli yönetici süreciyle alınmalıdır. Bu ilk sürüm otomatik davet e-postası göndermez; üye hesabı önce oluşturulmalıdır.
- Yapımcılar kendi profillerini, kendilerine atanmış dizileri, aktif lisans kayıtlarını ve gelir defteri satırlarını RLS ile sınırlandırılmış şekilde okuyabilir. Aylık gelir hesaplama, vergi/komisyon matrahı, dönem onayı ve gerçek ödeme akışı henüz uygulanmamıştır.


## Standart gelir paylaşımı (migration 009)

- Yeni lisans sözleşmeleri için yapımcı payı varsayılanı %40'tır; platform payı otomatik olarak kalan yüzdeyi hesaplar (varsayılan %60).
- Bu varsayılan yalnızca yeni sözleşme kaydına uygulanır. İmzalanan özel anlaşmalarda yapımcı payı değiştirilebilir; sistem platform payını otomatik olarak 100 eksi yapımcı payı olarak üretir.
- Paylaşımın hangi net/brüt gelir matrahı üzerinden yapılacağı, KDV, iade, ödeme mağazası komisyonu ve ödeme kuruluşu ücretlerinin muamelesi henüz karara bağlanmamıştır. Bu nedenle bu migration herhangi bir para tutarı hesaplamaz veya ödeme oluşturmaz.
- Mevcut sözleşmelerin oranları geriye dönük değiştirilmez. Migration 009, temel şema ve önceki migration'lar uygulandıktan sonra çalıştırılmalıdır.


## Monthly producer revenue statements (migration 010)

- Migration 010 adds monthly statement headers and auditable line items by series and source (advertising, vip_pool, adjustment).
- Each line stores gross revenue, documented deductions, distributable revenue, the contract-specific producer percentage, and the corresponding platform/producer allocations. Database constraints verify the arithmetic and percentage split.
- The producer share is stored as a snapshot on each line so later contract changes do not rewrite historical statements. The platform share is generated as the remainder.
- Producers can read only their own statements and statement lines through RLS. There are no client write policies; trusted server-side processing is required for statement creation, review, approval, reversal, and payment.
- This migration does not calculate revenue from ad events or VIP viewing, does not determine tax/VAT/store-fee treatment, and does not trigger payouts. The accounting basis must be approved before calculation code is enabled.
