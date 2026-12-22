# VizoraMax Short — gerçek kullanıcı kimlik doğrulama

**Durum:** İstemci kodu çalışma dalında hazır; canlıya alınmadı ve gerçek e-posta uçtan uca testi henüz yapılmadı.

## Eklenen dosyalar

- `auth.html`: Mobil uyumlu giriş, kayıt, şifre sıfırlama ve şifre yenileme ekranı.
- `auth.js`: Supabase Auth istemci akışları.
- `partner-entry.js`: Ana ekrana Üye Girişi bağlantısı.
- `index.html`: Eski demo giriş ve rol girişleri gerçek hesap sayfası / korumalı ortak panellerine yönlendirildi.

SDK sürümü `@supabase/supabase-js@2.121.0` olarak sabitlenmiştir. Tarayıcıda yalnızca Supabase publishable anahtarı bulunur; service-role veya secret anahtar kullanılmaz.

## Supabase URL Configuration gereksinimi

Supabase Dashboard → Authentication → URL Configuration:

- Site URL: `https://hakandemirci567-cmd.github.io/vizoramax-short-izle-/`
- Redirect URL allowlist içine şu adres eklenmeli:
  `https://hakandemirci567-cmd.github.io/vizoramax-short-izle-/auth.html`
- Şifre sıfırlama dönüşü `auth.html?mode=recovery` kullandığı için aynı sayfanın query parametreli dönüşüne izin verildiği doğrulanmalı. Gerekirse Supabase'in desteklediği güvenli path wildcard kuralı kullanılmalı; tüm alan adlarını kapsayan geniş wildcard eklenmemeli.

Bu Dashboard ayarı bu çalışma sırasında değiştirilemedi; projede mevcut allowlist'in bu adresi içerdiği doğrulanmış değildir.

## Önemli veritabanı notu

Canlı veritabanında `auth.users` tablosuna bağlı bir profil oluşturma trigger'ı bulunmadığı görüldü. Bu nedenle Supabase Auth hesabı oluşturulsa bile `public.profiles` satırı otomatik oluşmaz. `profiles` tablosunda istemciye açık INSERT politikası da yoktur. Güvenli profil oluşturma trigger'ı için ayrı bir migration hazırlanmalı ve migration geçmişi uyuşmazlığı çözüldükten sonra staging ortamında denenmelidir. Bu çalışma sırasında canlı şemaya dokunulmadı.

## Yayın öncesi kabul testleri

- [ ] Redirect URL allowlist ve Site URL doğrulandı.
- [ ] Yeni e-posta hesabı oluşturuldu; doğrulama e-postası ulaştı.
- [ ] Doğrulama bağlantısı uygulamaya geri döndü.
- [ ] Doğrulanmış hesapla giriş yapıldı.
- [ ] Yanlış şifreyle giriş reddedildi.
- [ ] Şifre sıfırlama bağlantısı çalıştı ve yeni şifre kaydedildi.
- [ ] Çıkış sonrası oturum kapandı.
- [ ] Profil oluşturma trigger'ı staging'de test edildi.
- [ ] Android tarayıcıda gerçek cihaz testi yapıldı.

## Dağıtım sınırı

Değişiklikler yalnızca `jarvis/platform-integration-audit` dalındadır. `main` dalına birleştirme veya GitHub Pages canlı dağıtımı yapılmadı.
