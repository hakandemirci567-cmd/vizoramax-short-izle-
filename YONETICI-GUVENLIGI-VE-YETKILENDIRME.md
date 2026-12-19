# VizoraMax Short — Yönetici Güvenliği ve Yetkilendirme

## Yönetici giriş standardı

- Yönetici hesabı Supabase Auth üzerinden doğrulanır.
- Yönetici rolü yalnızca güvenilir sunucu tarafından JWT `app_metadata.role=admin` alanına atanır. Kullanıcının düzenleyebildiği `user_metadata` hiçbir zaman yetki kaynağı değildir.
- Yönetici ekranındaki ayrıcalıklı işlemler için MFA zorunludur; veritabanı politikaları JWT'nin `aal2` seviyesini de kontrol eder.
- Yönetici daveti ve rol ataması yalnızca güvenilir sunucu/operasyon sürecinden yapılır.
- Parola sıfırlama ve e-posta doğrulama Supabase Auth akışından yürütülür.
- Yönetici cihazında uzun süreli açık oturum bırakılmamalı; oturum yenileme ve çıkış akışları test edilmelidir.

## Yetki seviyeleri

| Rol | Yetki |
|---|---|
| İzleyici | Yayınlanmış katalog, kendi listesi ve izleme ilerlemesi |
| Yapımcı | Kendi stüdyosu, sözleşmeleri, içerikleri ve gelir raporları |
| İçerik editörü | İçerik inceleme ve yayın hazırlığı; finans ve kullanıcı yönetimi yok |
| Finans yöneticisi | Mutabakat ve ödeme onayı; içerik/yetki yönetimi yok |
| Ana yönetici | Kullanıcı, rol, platform ayarı ve kritik işlemler |

Rol bazlı erişim yalnızca arayüzde buton saklamakla sağlanmaz. Her işlem sunucu tarafında ve RLS/veritabanı politikalarında tekrar doğrulanmalıdır. İlk uygulama sürümünde tek yönetici rolü kullanılacaksa dahi MFA ve sunucu tarafı doğrulama korunmalıdır.

## Finansal güvenlik

- Tarayıcı ve mobil istemciler finans tablolarına kayıt ekleyemez, kayıt değiştiremez veya ödeme durumunu güncelleyemez.
- Finans kayıtları yalnızca korumalı sunucu işlemleriyle oluşturulur.
- Ödeme sağlayıcısı webhook imzası doğrulanır; aynı olayın tekrar işlenmesi idempotency anahtarıyla engellenir.
- Ödeme "paid" yapılmadan önce sağlayıcıdan sonuç doğrulanır ve harici referans saklanır.
- Kritik işlemler aktör, zaman, kayıt, önceki/yeni durum ve gerekçe ile denetim kaydına yazılır.
- Supabase service_role anahtarı GitHub'a, HTML/JavaScript'e veya mobil uygulamaya konulmaz; yalnızca sunucu sırlarında tutulur.

## Uygulama ve test sırası

1. Supabase Auth e-posta doğrulama, parola kurtarma ve MFA yapılandırması.
2. Yönetici rolünün güvenilir operasyon süreciyle atanması.
3. AAL1 yönetici oturumunun finans/yönetim işlemlerine erişemediğinin testi.
4. AAL2 yönetici oturumunun yalnızca izinli işlemleri yapabildiğinin testi.
5. İzleyicinin başka kullanıcının verisini; yapımcının başka stüdyonun verisini okuyamadığının testi.
6. İstemcinin finans kayıtlarına doğrudan yazamadığının testi.
7. Webhook tekrarları, sahte imza, başarısız ödeme ve düzeltme senaryolarının testi.

## Uygulama durumu

Bu belge ve migration güvenlik gereksinimlerini kod tabanına kaydeder. Migration henüz Supabase'e uygulanmadı. MFA sağlayıcı ayarları, güvenilir yönetici rol ataması, sunucu uçları ve gerçek uçtan uca testler tamamlanmadan yönetici paneli canlı kullanım için hazır kabul edilmemelidir.
