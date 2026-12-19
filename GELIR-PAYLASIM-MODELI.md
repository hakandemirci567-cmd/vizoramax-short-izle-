# VizoraMax Short — Yapımcı Gelir Paylaşımı ve Aylık Mutabakat

## 1. Standart paylaşım kararı

Standart içerik ortaklığı için:
- **Platform payı: %60**
- **İçerik üreticisi/yapımcı payı: %40**

Özel ve stratejik ortaklıklarda oran, sözleşmede ayrıca müzakere edilebilir. Standart oran dışındaki her anlaşma yazılı sözleşmede açıkça belirtilmelidir.

## 2. Paylaşımın hesaplandığı tutar

Yüzdeler, doğrulanmış **dağıtılabilir net gelir** üzerinden uygulanır. Her gelir kalemi için brüt tahsilat, iade/ters ibraz, doğrulanmış doğrudan üçüncü taraf kesintileri ve ilgili dolaylı vergi tutarları ayrı ayrı gösterilir. Hangi vergi ve komisyonun hangi tarafça taşınacağı, sözleşme ve ilgili ülkenin muhasebe/vergi kuralları doğrultusunda belirlenir.

Genel platform işletme giderleri (genel yazılım, yönetim, pazarlama, genel personel ve benzeri ortak giderler) yapımcının %40 payından düşülmez; platform kendi %60 payından karşılar. Yapımcıya ait paydan kesinti ancak doğrudan ilgili, belgeli ve sözleşmede önceden açıkça tanımlanmış bir kalem için yapılabilir.

## 3. Gelir kaynakları

### Reklam geliri
Reklam sağlayıcısının doğrulanmış raporları ve olay kayıtları esas alınır. İptal edilen, geçersiz veya ters ibraz edilen gösterimler gelir kabul edilmez. Dizi/bölüm bazında ilişkilendirilebilen gelir ilgili yapımcının hesabına yazılır.

### VIP geliri
VIP gelirinin yapımcılara dağıtılacak kısmı ayrı bir havuz ve açık bir dağıtım yöntemiyle hesaplanmalıdır. İzlenme dakikası / nitelikli izlenme gibi ölçütler, bot ve tekrar izleme suistimallerine karşı kurallarla birlikte tanımlanmadan otomatik ödeme hesabı açılmaz. Havuzun büyüklüğü, mağaza komisyonları, iadeler, vergiler ve ülke bazlı fiyatlandırma ile mutabık olmalıdır.

### Diğer gelirler
Sponsorlu içerik, lisanslama veya özel kampanya gibi gelirler, ilgili sözleşmede hangi yapımcıya ve hangi paylaşım oranına tabi oldukları açıkça yazılarak kaydedilir.

## 4. Aylık hesap özeti

Her yapımcıya aylık olarak aşağıdaki döküm sunulur:

| Alan | Açıklama |
|---|---|
| Dönem | Hesabın ait olduğu ay ve tarih aralığı |
| Brüt gelir | Sağlayıcı raporunda görünen doğrulanmış gelir |
| İade/ters ibraz | İlgili döneme ait geri alınan tutarlar |
| Doğrudan kesintiler | Sözleşmeye ve belgeye dayalı üçüncü taraf işlem/sağlayıcı ücretleri |
| Uygulanabilir dolaylı vergiler | Muhasebe kontrolüyle ayrıştırılan tutarlar |
| Dağıtılabilir net gelir | Paylaşım yüzdesinin uygulandığı matrah |
| Platform payı | Standart anlaşmada %60 |
| Yapımcı payı | Standart anlaşmada %40 |
| Önceki dönem düzeltmesi | Varsa açıklaması ve referansı |
| Ödeme durumu | Hesaplandı, mutabık, onaylandı veya ödendi |

Örnek: Dağıtılabilir net gelir 100.000 TL ise standart anlaşmada platform payı 60.000 TL, yapımcı payı 40.000 TL olur. Bu örnek vergi veya gerçek gelir tahmini değildir; yalnızca yüzde hesabını gösterir.

## 5. Mutabakat ve ödeme kontrolü

1. Reklam ve ödeme sağlayıcılarından dönem raporları alınır.
2. Raporlar tahsilat, iade, ters ibraz ve komisyon kayıtlarıyla karşılaştırılır.
3. Dizi ve yapımcı eşleştirmeleri, aktif lisans sözleşmeleriyle doğrulanır.
4. Dağıtılabilir gelir ve sözleşmedeki oran hesaplanır.
5. Yönetici kontrolü ve onayı alınır.
6. Ödeme yapıldığında ödeme referansı ve tarihi kaydedilir.
7. Düzeltmeler eski kayıtları silmek yerine ters kayıt ve açıklama ile izlenir.

## 6. Güven ve denetim

- Yapımcı yalnızca kendi sözleşmelerini, içerik raporlarını ve gelir dökümünü görür.
- Her hesaplama dönemi, kullanılan oran ve hesaplama sürümü saklanır.
- Her ödeme sağlayıcı raporu ve düzeltme bir referansla ilişkilendirilir.
- Hesaplama, onay ve ödeme yetkileri birbirinden ayrılır.
- Tarayıcıdan gelen istemci verisi, gelir veya ödeme kanıtı kabul edilmez.

## 7. Vergi ve hukuki uygulama

Bu model ticari hesaplama çerçevesidir; vergi beyannamesi veya hukuki görüş değildir. Türkiye'de yapımcıların şirket/şahıs işletmesi/fatura veya diğer yasal belge durumları, KDV ve stopaj uygulaması, yabancı yapımcı ödemeleri, döviz ve platformun kendi vergi yükümlülükleri mali müşavir ve hukuk danışmanıyla sözleşme öncesinde netleştirilmelidir. Vergi kesintileri otomatik olarak yapımcı payından düşülmemeli; kimin hangi yükümlülüğü taşıdığı sözleşmede ve muhasebe akışında açık olmalıdır.

## 8. Uygulama durumu

Bu belge standart %60/%40 kararını ve hesap verebilir mutabakat akışını tanımlar. SQL migration, aylık hesap partisi ve gelir satırları için veri yapısını hazırlar; tek başına canlı gelir hesaplaması, reklam entegrasyonu, VIP havuzu, vergi hesaplama veya banka ödemesi başlatmaz. Gerçek hesaplama servisleri, sağlayıcı raporları ve mali müşavir onayı bağlanmadan yapımcıya otomatik ödeme yapılmamalıdır.
