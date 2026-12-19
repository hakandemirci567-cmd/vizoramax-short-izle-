# VizoraMax Short — Finans Paneli ve Yapımcı Raporları

## Yönetici finans ekranı

Yönetim panelinin finans alanı aşağıdaki bölümlerden oluşacaktır:

1. **Genel görünüm:** Seçilen dönemde brüt gelir, dağıtılabilir net gelir, platform payı, yapımcı payı, bekleyen ödemeler ve tamamlanan ödemeler.
2. **Gelir kaynakları:** Reklam, VIP dağıtım havuzu, sponsorluk, lisanslama ve diğer gelirler.
3. **Yapımcı hesapları:** Yapımcı adı, aktif sözleşme, paylaşım oranı, dönem kazancı, önceki dönem düzeltmeleri ve ödeme durumu.
4. **Dizi performansı:** Dizi başına nitelikli izlenme, reklam geliri, VIP havuzu katkısı, dağıtılabilir gelir ve yapımcı payı.
5. **Mutabakat:** Sağlayıcı raporlarıyla eşleştirme, farkların incelenmesi, dönem kilitleme ve yönetici onayı.
6. **Ödeme geçmişi:** Onaylanan, işleme alınan, ödenen veya başarısız olan ödemeler; harici ödeme referansı ve tarih.

## Yapımcı portalı

Yapımcı yalnızca kendi stüdyosunu ve sözleşmelerini görebilir. Portalda:
- Aylık kazanç özeti
- Dizi bazında gelir tablosu
- Reklam ve VIP gelir ayrımı
- Uygulanan paylaşım yüzdesi
- İade ve düzeltme açıklamaları
- Ödeme bekleyen ve ödenen tutarlar
- İndirilebilir dönem raporu (CSV/PDF, sonraki geliştirme)

bulunacaktır.

## Hesaplama ilkeleri

- Standart sözleşme: %60 platform / %40 yapımcı.
- Özel anlaşma oranları yalnızca imzalı ve aktif sözleşmeden okunur.
- Paylaşım yüzdesi, sözleşmede tanımlanan dağıtılabilir net gelir matrahına uygulanır.
- Platformun genel işletme giderleri yapımcı payından düşülmez.
- Doğrudan kesintiler yalnızca belgeli ve sözleşmede açıkça tanımlıysa uygulanır.
- Para birimleri birbirine çevrilmeden ayrı tutulur; dönüşüm gerekiyorsa kur kaynağı, tarih ve kur değeri kaydedilir.
- Aynı sağlayıcı işlemi iki kez gelir yazılmamalıdır.
- Dönem kapatıldıktan sonra düzeltme, eski kaydı silmek yerine yeni ve izlenebilir kayıtla yapılır.

## Ödeme güvenliği

Hesaplanan kazanç, ödenmiş para anlamına gelmez. Ödeme için ayrı onay ve ödeme sağlayıcısı doğrulaması gerekir. "Ödendi" durumu ancak doğrulanmış harici ödeme referansı ve ödeme tarihiyle işaretlenebilir. İstemci tarayıcısı veya mobil uygulama ödeme durumunu kendisi değiştiremez.

## Uygulama aşaması

Veritabanı migration dosyaları raporların saklanacağı yapıyı hazırlar. Yönetici ekranı, yapımcı portalı, gerçek reklam/VIP veri bağlantıları, rapor dışa aktarma, ödeme sağlayıcısı ve muhasebe mutabakatı ayrıca geliştirilip test edilmelidir. Migration'lar Supabase üzerinde henüz uygulanmış sayılmaz.
