# VizoraMax Short — Teknik Altyapı Yol Haritası

Bu belge, mevcut statik ön yüzün gerçek bir yayın platformuna dönüştürülmesi için karar ve uygulama planıdır. Bu dosya tek başına herhangi bir sunucu, üyelik, ödeme veya video hizmetini etkinleştirmez.

## 1. Mevcut durum

- `index.html` tarayıcıda çalışan bir ön yüz prototipidir.
- Katalog, favoriler ve izleme geçmişi şu anda `localStorage` içinde tutulur; başka cihazlarla senkronize olmaz.
- İçerik yönetimi ekranı yerel önizlemedir; güvenli yönetici paneli değildir.
- Video oynatıcı, doğrudan erişilebilir video URL'si verilirse tarayıcıda oynatmayı dener. Video barındırma, dönüştürme, erişim yetkisi ve CDN altyapısı bağlı değildir.
- Üyelik, VIP tahsilatı, reklam ağı, yapımcı hesabı ve gelir paylaşımı henüz etkin değildir.

## 2. Android ve iOS cihaz hedefi

VizoraMax Short, ilk günden Android ve iOS ekosistemlerini birlikte hedefleyecek şekilde tasarlanır. Telefon ve tablet ekranları temel alınır; web sitesi de masaüstü, Android Chrome ve iOS Safari üzerinde uyumlu çalışır.

- **Tek hesap, ortak katalog:** Android, iPhone, iPad ve web aynı kullanıcı hesabını, içerik kataloğunu, favorileri ve izleme ilerlemesini kullanır.
- **Tek merkezî backend:** Platformlara özel ayrı kullanıcı/veri sistemleri kurulmaz. Yetkilendirme, içerik, izleme geçmişi ve üyelik durumu ortak sunucu üzerinden yönetilir.
- **Uygulama yaklaşımı:** Android ve iOS uygulamalarında ortak kod tabanlı çözüm ile ayrı yerel uygulama seçenekleri; performans, video oynatma, altyazı, erişilebilirlik, mağaza gereklilikleri ve bakım maliyeti karşılaştırılarak seçilir. Teknoloji henüz kesinleştirilmemiştir.
- **Video deneyimi:** Dikey 9:16 oynatıcı, tam ekran, güvenilir devam etme, altyazı seçimi, ağ değişiminde toparlanma ve farklı ekran boyutlarına uyum her iki platformda test edilir.
- **Cihaz özellikleri:** Güvenli oturum saklama, Android ve Apple bildirim altyapıları, uygulama bağlantıları (deep links), paylaşım menüsü ve güvenli geri dönüş davranışları planlanır.
- **VIP ve mağaza ödemeleri:** Web, Google Play ve Apple App Store ödeme kuralları ayrı ayrı incelenir. Mobil uygulamalarda dijital üyelik satışı için ilgili mağazaların güncel faturalandırma ve uygulama inceleme kuralları uygulanır; mağaza dışı ödeme yönlendirmesi varsayılan olarak eklenmez.
- **Gizlilik ve izinler:** Bildirim, takip/analitik ve kişisel veri izinleri gerektiği yerde açıkça istenir; uygulama gereksiz cihaz izinleri talep etmez.
- **Kalite kontrol:** Gerçek Android cihazlarda ve iPhone/iPad üzerinde ekran, ses, video, altyazı, yön değişimi, erişilebilirlik, ağ koşulları ve uygulama yaşam döngüsü test edilir.

## 3. Önerilen ilk mimari

### Web ön yüzü
- Mevcut marka, tasarım dili ve mobil deneyim korunur.
- Arayüz, doğrudan veritabanına yönetici yetkisiyle erişmez.
- Üyelik ve içerik işlemleri kimliği doğrulanmış oturum üzerinden yapılır.

### Kimlik doğrulama ve veritabanı
- İlk teknik prototip için Supabase değerlendirilebilir: PostgreSQL, e-posta/parola kimlik doğrulaması ve satır düzeyinde güvenlik (RLS) tek hizmette sunulur.
- Geliştirme aşamasında ücretsiz katman kullanılabilir; ücretsiz projeler bir haftalık düşük etkinlikten sonra duraklatılabilir ve üretim için otomatik yedekleme sunulmaz. Bu nedenle ücretsiz katman kalıcı üretim altyapısı olarak varsayılmamalıdır.
- Üretime geçmeden önce yedekleme, erişim, veri aktarımı, hizmet sürekliliği, maliyet ve Türkiye'deki veri koruma yükümlülükleri ayrıca değerlendirilir.
- Firebase Spark ücretsiz başlangıç alternatifi olarak karşılaştırılabilir; ancak bazı hizmetlerde kota aşılınca kullanım sonraki döneme kadar durabilir. Bu davranış izleme platformu için ayrıca risk değerlendirmesi gerektirir.

## 4. İlk veri modeli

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

## 5. Güvenlik kuralları

1. Yönetici ve servis anahtarları tarayıcı koduna kesinlikle konulmaz.
2. Tüm kullanıcıya açık tablolarda RLS etkinleştirilir; açıkça izin verilmeyen erişim reddedilir.
3. Kullanıcı yalnızca kendi profilini, favorilerini ve izleme ilerlemesini görebilir/değiştirebilir.
4. Yapımcı yalnızca kendisine atanmış içerik ve raporları görebilir.
5. İçerik yayınlama, sözleşme, gelir düzeltme ve ödeme onayı yalnızca yetkili sunucu tarafı işlemleriyle yapılır.
6. Ödeme sonucu tarayıcıdan gelen başarı mesajına göre değil, ödeme sağlayıcısının imzalı sunucu bildirimiyle doğrulanır.
7. Her yönetici işlemi kullanıcı, zaman, işlem ve önce/sonra değerleriyle denetlenir.
8. Gizli anahtarlar GitHub deposuna veya istemci dosyalarına yazılmaz.

## 6. Video ve yayın

- Video dosyaları GitHub deposunda veya web sitesinin statik dosyalarında tutulmaz.
- Kısa diziler için adaptif yayın, farklı çözünürlükler, altyazı, erişim kontrolü ve CDN sunan bir video hizmeti gerekir.
- Cloudflare Stream teknik adaydır; depolanan video dakikası ve izletilen dakika üzerinden ücretlendirilir. Bu nedenle içerik süresi ve izlenme senaryosu hesaplanmadan ücretli kullanım başlatılmaz.
- Her bölümün video kimliği, erişim politikası, dil/altyazı bilgisi ve yayın durumu veritabanında saklanır.

## 7. Uygulama sırası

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

## 8. Yayına çıkış koşulları

- Güvenlik kuralları ve yetki testleri geçmeden gerçek kullanıcı verisi alınmaz.
- Ödeme ve reklam gelirleri gerçek sağlayıcı kayıtlarıyla mutabık olmadan yapımcıya ödeme hesaplanmaz.
- Lisans ve yayın hakları doğrulanmadan içerik yayınlanmaz.
- Ücretsiz geliştirme kotası, gerçek izleyici trafiği için yeterli kabul edilmez.
- Alan adı, barındırma, video, e-posta, ödeme, yedekleme ve vergi/muhasebe maliyetleri birlikte hesaplanır.

## 9. Karar durumu

Supabase, geliştirme prototipi için ilk değerlendirilecek adaydır; henüz kullanıcı hesabına bağlanmamış ve kesin üretim sağlayıcısı olarak seçilmemiştir. Video hizmeti, ödeme sağlayıcısı ve canlıya geçiş kararı ayrıca verilecektir. Hiçbir ücretli hizmet kullanıcı onayı olmadan etkinleştirilmez.

## 10. Android ve iOS uygulama mimarisi karşılaştırması

Bu karşılaştırma bir teknoloji seçimini kesinleştirmez. Amaç, mevcut HTML/CSS/JavaScript web prototipini, bütçeyi ve dikey video platformunun ihtiyaçlarını birlikte değerlendirmektir.

| Yaklaşım | Güçlü yönleri | Dikkat edilmesi gerekenler | VizoraMax Short açısından |
|---|---|---|---|
| **Capacitor (web tabanlı yerel uygulama kabuğu)** | Mevcut web arayüzü büyük ölçüde yeniden kullanılabilir; Android, iOS ve web için tek web kod tabanı; yerel özelliklere eklentilerle erişim | WebView tabanlı deneyim; video oynatıcı, DRM/korumalı yayın, arka plan davranışı ve mağaza gereklilikleri ayrıca doğrulanmalı; mevcut tek HTML dosyası doğrudan üretim uygulaması değildir, derleme yapısı ve güvenli API bağlantıları hazırlanmalıdır | **İlk teknik deneme için en düşük yeniden-yazım maliyetli aday.** Önce video, oturum, derin bağlantı ve mağaza incelemesi prototipiyle doğrulanmalı |
| **Flutter** | Tek Dart kod tabanıyla Android/iOS; tutarlı ve özel tasarlanabilen arayüz; yerel video oynatma eklentisi mevcut | Mevcut HTML arayüzü doğrudan uygulamaya dönüşmez; arayüzün büyük bölümü yeniden yazılır; web sürümü ayrı tasarım/uyarlama ve tarayıcı testi gerektirebilir | Yüksek kaliteli, uygulama odaklı deneyim için güçlü aday; fakat mevcut web işini yeniden kullanma oranı düşüktür |
| **React Native** | Android/iOS için yerel arayüz bileşenleri; JavaScript/React ekosistemi; yerel modüllerle platform özelliklerine erişim | Mevcut düz HTML/CSS/JavaScript ekranları doğrudan React Native ekranı değildir; yeniden yazım ve video/altyazı kütüphanesi seçimi gerekir | İleride React/JavaScript mobil ekip kurulursa güçlü aday; mevcut prototipe tak-çalıştır çözüm değildir |
| **Ayrı yerel uygulamalar (Kotlin/Android ve Swift/iOS)** | Her platformda en doğrudan yerel entegrasyon ve en ayrıntılı kontrol | İki ayrı uygulama geliştirme/bakım yükü; daha fazla uzmanlık, zaman ve maliyet | Başlangıç için gereğinden ağır; özel performans veya platform özelliği zorunlu hâle gelirse yeniden değerlendirilebilir |

### Ön değerlendirme

1. İlk denenecek seçenek **Capacitor ile sınırlı bir teknik prototip** olmalıdır; bu bir nihai teknoloji kararı değildir.
2. Prototipte gerçek bir test videosu, altyazı, oturum açma, güvenli API erişimi, uygulama bağlantıları ve Android/iOS yaşam döngüsü denenir.
3. Video deneyimi web tabanlı kabukta kararlı çalışmazsa Flutter ve React Native aynı test senaryolarıyla karşılaştırılır.
4. Flutter/React Native/Capacitor seçimi yalnızca ekran görüntüsüne göre değil; gerçek cihazda video kararlılığı, erişilebilirlik, uygulama boyutu, hata toparlama, bakım yükü ve toplam maliyete göre yapılır.
5. Hiçbir ücretli araç, barındırma veya mağaza hesabı kullanıcı onayı olmadan satın alınmaz/etkinleştirilmez.

Resmî teknik kaynaklar:
- Capacitor: https://capacitorjs.com/docs
- Capacitor mevcut web projesine ekleme: https://capacitorjs.com/docs/getting-started
- Flutter mimarisi: https://docs.flutter.dev/resources/architectural-overview
- Flutter video oynatma: https://docs.flutter.dev/cookbook/plugins/play-video
- React Native yerel bileşenler: https://reactnative.dev/docs/intro-react-native-components
- React Native yerel platform bağlantıları: https://reactnative.dev/docs/native-platform

## 11. Android, iOS ve web cihaz test planı

Testler önce ücretsiz/emülatör ortamında, ardından temsilî gerçek cihazlarda yapılır. Her modelin tek tek test edilmesi şart değildir; küçük, orta ve büyük ekranı ve farklı işletim sistemi sürümlerini temsil eden cihazlar seçilir.

### 11.1 Test cihazı ve tarayıcı kapsamı

| Platform | Asgari test kapsamı |
|---|---|
| Android telefon | Küçük ekranlı ve büyük ekranlı en az iki temsilî cihaz; güncel Android sürümü ve desteklenecek daha eski bir sürüm |
| Android tarayıcı | Chrome ve Samsung Internet |
| Android tablet / katlanabilir | Bir tablet emülatörü; imkân varsa bir gerçek tablet veya katlanabilir cihaz |
| iPhone | Güncel iOS sürümünde bir gerçek iPhone; destek aralığını kontrol etmek için daha eski bir cihaz/emülatör profili |
| iPad | Dikey ve yatay kullanım; bölünmüş ekran/çoklu görev davranışı |
| iOS tarayıcı | Safari; uygulama içi web görünümü gerekiyorsa ayrıca test |
| Masaüstü web | Chrome, Safari ve Edge üzerinde dar/geniş pencere |

Gerçek cihaz bulunmayan aşamada emülatör sonuçları yalnızca ön kontrol sayılır; özellikle ağ üzerinden video oynatma gerçek iPhone ve Android cihazında doğrulanmadan onay verilmez.

### 11.2 Fonksiyonel test senaryoları

| Kod | Test | Başarı ölçütü |
|---|---|---|
| C-01 | İlk açılış ve logo | Resmî VizoraMax Short logo/ikon doğru görünür; ekran taşması olmaz |
| C-02 | Kayıt, giriş ve çıkış | Hesap güvenli açılır/kapanır; hata mesajları anlaşılırdır |
| C-03 | Cihazlar arası senkronizasyon | Aynı hesapta favoriler ve izleme konumu Android, iPhone, iPad ve web arasında eşleşir |
| C-04 | Katalog, arama ve kategoriler | Kartlar, metinler ve filtreler küçük/büyük ekranlarda taşmadan çalışır |
| C-05 | Dikey video | 9:16 video doğru oranla açılır; görüntü kesilmez veya esnemez |
| C-06 | Oynat/duraklat ve ilerletme | Dokunmatik kontroller ve zaman çizgisi doğru çalışır |
| C-07 | Altyazı | Türkçe/İngilizce altyazı açılıp kapanır; senkron bozulmaz |
| C-08 | Ağ kesintisi | Wi-Fi/mobil veri değişiminde uygulama hata verirken kilitlenmez; bağlantı gelince toparlanır |
| C-09 | Arka plana alma | Uygulamadan çıkıp dönünce oynatma ve izleme konumu tutarlı davranır |
| C-10 | Ekran kilidi ve ses | Kilit/açma, kulaklık takma-çıkarma ve ses odağı güvenli yönetilir |
| C-11 | Ekran yönü | Dikey izleme deneyimi korunur; tablet yatay kullanımında arayüz uyum sağlar |
| C-12 | Güvenli alan ve klavye | Çentik, alt gezinme alanı ve açılan klavye içerik/düğmeleri örtmez |
| C-13 | Derin bağlantı ve paylaşım | Paylaşılan dizi bağlantısı uygulama yüklüyse doğru ekrana; değilse web sayfasına gider |
| C-14 | Bildirim | İzin verilmeden bildirim gönderilmez; dokunulduğunda doğru içerik açılır |
| C-15 | Favori ve izleme geçmişi | Sunucuda kaydedilir; uygulama yeniden kurulunca giriş sonrası geri gelir |
| C-16 | VIP üyelik durumu | Satın alma, iptal, yenileme ve geri yükleme sunucu doğrulamasıyla tutarlı görünür |
| C-17 | Erişilebilirlik | Ekran okuyucu etiketleri, yazı büyütme, kontrast ve azaltılmış hareket ayarları kullanılabilir |
| C-18 | Performans ve pil | Kaydırma/oynatma sırasında aşırı ısınma, bellek artışı veya beklenmedik pil tüketimi görülmez |

### 11.3 Ağ ve video kalite testleri

- Güçlü Wi-Fi, normal mobil veri, yavaş bağlantı ve bağlantı kesilip geri gelmesi ayrı ayrı denenir.
- Video başlangıç süresi, ara belleğe alma, görüntü kalitesi değişimi, ses-video senkronu ve bölüm sonu davranışı kaydedilir.
- Uygulama arka plana alındığında, ekran kilitlendiğinde veya gelen arama olduğunda oynatmanın nasıl devam edeceği ürün kararıyla tutarlı olmalıdır.
- Desteklenecek video biçimi/akış protokolü, altyazı standardı ve varsa DRM gereksinimi video sağlayıcısı seçilmeden önce doğrulanır.
- Otomatik oynatma, sesin varsayılan durumu ve hücresel veri kullanımı kullanıcı kontrolünü ve platform davranışlarını gözetmelidir.

### 11.4 Yayın öncesi geçiş kapıları

- **Kapı A — Web:** Android Chrome, Samsung Internet ve iOS Safari temel akışları geçer.
- **Kapı B — Uygulama prototipi:** Android ve iOS gerçek cihazında giriş, katalog, video, altyazı, geri dönüş ve derin bağlantı geçer.
- **Kapı C — Hesap ve veri:** Aynı hesapta cihazlar arası favori/izleme senkronizasyonu ve yetki testleri geçer.
- **Kapı D — Ticari işlemler:** Test ortamında satın alma, iptal, yenileme, geri yükleme ve sunucu doğrulaması geçer; gerçek tahsilat ancak açık onay ve mağaza hazırlığı sonrasında açılır.
- **Kapı E — Mağaza ve güvenlik:** Gizlilik metinleri, veri beyanları, destek/hesap silme akışları, erişilebilirlik, hata izleme ve güvenlik kontrolleri tamamlanır.

Her test için cihaz modeli, işletim sistemi sürümü, uygulama/web sürümü, test tarihi, sonuç (geçti/kaldı), hata kaydı ve yeniden test sonucu tutulur.

## 12. Mağaza üyeliği ve ödeme uyumluluğu

VIP, reklamsız izleme ve dijital içerik erişimi sunduğu için Android ve iOS mağaza ödeme kuralları uygulama mimarisinin erken aşamasında ele alınmalıdır.

- Google Play'de uygulama içinden dijital abonelik veya reklamsız içerik erişimi satışı, kural olarak Google Play Billing gerektirir; istisnalar ve ülkeye/programa bağlı alternatifler ayrıca doğrulanır.
- Apple App Store'da uygulama içi dijital özellik/abonelik kilidi açma işlemleri için kural olarak In-App Purchase hükümleri uygulanır; bölgesel istisnalar ve güncel yönergeler yayın öncesinde incelenir.
- Web, Google Play ve Apple satın almaları tek bir sunucu üyelik kaydına bağlanır; ancak her mağazanın makbuz/doğrulama ve iptal/yenileme akışı ayrı uygulanır.
- Mağaza dışına ödeme yönlendiren düğme veya bağlantı varsayılan olarak eklenmez. Ülke, program ve uygulama türüne göre izin verilen akış hukuk ve mağaza politikası incelemesinden sonra kararlaştırılır.
- Kullanıcıya fiyat, fatura dönemi, otomatik yenileme, iptal ve üyelik yönetimi açıkça gösterilir.

Resmî politika kaynakları:
- Apple App Review Guidelines: https://developer.apple.com/app-store/review/guidelines/
- Google Play Payments policy: https://support.google.com/googleplay/android-developer/answer/9858738
- Google Play abonelik açıklamaları: https://support.google.com/googleplay/android-developer/answer/140504
- Android uyarlanabilir uygulama kalitesi: https://developer.android.com/docs/quality-guidelines/adaptive-app-quality
- Apple erişilebilirlik testleri: https://developer.apple.com/documentation/accessibility/performing-accessibility-testing-for-your-app

## 13. Geçici teknik karar

- Web sitesi, ortak katalog ve ortak backend ana ürün altyapısı olmaya devam eder.
- İlk mobil teknik deneme için **Capacitor** değerlendirilecek; henüz Android/iOS uygulaması oluşturulmayacak.
- Capacitor prototipi video, altyazı, hesap oturumu, derin bağlantı, güvenli alanlar ve uygulama yaşam döngüsü testlerini geçemezse Flutter ve React Native karşılaştırmalı prototip aşamasına alınır.
- Üretim teknoloji seçimi, gerçek cihaz testleri ve toplam sahip olma maliyeti görülmeden kesinleştirilmez.
- Bu plan bir geliştirme ve test belgesidir; uygulamanın mağazalarda yayımlandığı veya testlerin tamamlandığı anlamına gelmez.

## 14. Ücretsiz geliştirme ortamı ve bilgisayar gereksinimleri

Bu bölüm, mobil uygulama prototipine başlamadan önce geliştirme bilgisayarının ve ücretsiz araçların yeterliliğini kontrol etmek için eklendi. Gereksinimler kullanılan Capacitor/Android Studio/Xcode sürümüne göre değişebilir; kurulum günü resmî belgelerdeki sürümler yeniden kontrol edilir.

### 14.1 Geliştirme ortamı

- **Ortak web/Capacitor araçları:** Node.js ve npm gerekir. Kullanılacak Capacitor ana sürümünün resmî Node.js sürüm şartı esas alınır.
- **Android:** Android Studio ve Android SDK gerekir. Android Studio kendi uyumlu JDK kurulumunu sağlayabilir. İlk deneme gerçek Android telefonda USB hata ayıklama ile yapılabilir; emülatör ayrıca bilgisayar kaynağı tüketir.
- **iOS:** Yerel derleme ve Xcode ile test için macOS çalışan bir Mac gerekir. Windows bilgisayar Android geliştirme ve web geliştirme için kullanılabilir; tek başına Xcode/iOS yerel derlemesi yapamaz. Mac yoksa yalnızca daha sonra doğrulanacak bir bulut derleme hizmeti alternatif olabilir; bu seçenek ücretsiz veya sınırsız kabul edilmez.
- **Kod düzenleme ve sürüm kontrolü:** VS Code ve Git ücretsiz kullanılabilir; ancak Android Studio ve Xcode platform derleme araçlarının yerini tutmaz.

### 14.2 Bilgisayar alımında kontrol edilecekler

Android Studio'nun resmî Windows gereksinimlerinde IDE için en az 8 GB RAM, IDE ve emülatör birlikte kullanılacaksa en az 16 GB RAM belirtilir; önerilen RAM 32 GB'tır. Resmî gereksinimler ayrıca boş disk alanı ve sanallaştırma desteği ister. Bu nedenle yalnızca işlemcinin i5 olması yeterli karar ölçütü değildir.

- **RAM:** Android Studio + emülatör için 16 GB hedeflenir; 8 GB daha sınırlı kullanım içindir.
- **İşlemci:** Tam model ve nesil kontrol edilir. Bazı düşük güç tüketimli Intel U/N serileri resmî Android Studio önerilerinde performans açısından tavsiye edilmez.
- **Depolama:** 256 GB SSD başlangıçta kullanılabilir olabilir; ancak işletim sistemi, Android Studio, SDK paketleri, emülatör görüntüleri ve proje dosyaları alanı hızla tüketebilir. Mümkünse yükseltilebilir SSD veya daha geniş depolama tercih edilir.
- **Sanallaştırma:** Windows bilgisayarda Intel VT-x veya AMD-V desteği ve BIOS/UEFI ayarında etkin olması emülatör için kontrol edilir.
- **İşletim sistemi:** Android geliştirme için desteklenen 64-bit Windows sürümü; iOS yerel geliştirme için uyumlu macOS çalışan Mac gerekir.

### 14.3 Ücretsiz ve kontrollü başlangıç sırası

1. Yeni bilgisayarın tam işlemci modeli, RAM miktarı, işletim sistemi ve SSD kapasitesi doğrulanır.
2. Önce ücretsiz web geliştirme araçları (Git, Node.js, VS Code) kurulur; ücretli hesap veya hizmet açılmaz.
3. Android Studio ve SDK kurulur; ilk test emülatör yerine mümkünse kullanıcının mevcut Android telefonu üzerinde yapılır.
4. Mevcut web prototipinin ayrı bir geliştirme kopyasında Capacitor deneme kabuğu hazırlanır; ana dala dokunulmaz.
5. Uygulama kabuğunda katalog ve test videosu çalıştırılır; video, altyazı, oturum ve geri dönüş davranışı ölçülür.
6. iOS için Mac erişimi ve Xcode gereksinimi ayrıca çözülmeden iOS uygulaması derlenmiş veya test edilmiş sayılmaz.
7. Herhangi bir ücretli bulut derleme, Mac kiralama, geliştirici üyeliği veya mağaza hesabı yalnızca maliyet ve gereklilikler netleştikten ve kullanıcı açıkça onayladıktan sonra değerlendirilir.

Resmî kaynaklar:
- Capacitor ortam gereksinimleri: https://capacitorjs.com/docs/getting-started/environment-setup
- Capacitor mevcut web projesine ekleme: https://capacitorjs.com/docs/getting-started
- Android Studio sistem gereksinimleri: https://developer.android.com/studio/install
- Apple Xcode sistem gereksinimleri: https://developer.apple.com/xcode/system-requirements/

**Açık karar:** Kullanıcının bilgisayarının tam RAM miktarı, i5 işlemci nesli/modeli ve işletim sistemi henüz doğrulanmadı. Bu bilgiler gelmeden bilgisayarın Android geliştirmeye yeterli olduğu söylenemez. Mac erişimi doğrulanmadan da iOS yerel derleme planı kesinleştirilmez.
