# VizoraMax Short — Güvenli video oynatma

## Edge Function
`supabase/functions/get-playback-url/index.ts` oturum doğrulaması yapar, yalnızca yayımlanmış bölüm + yayımlanmış dizi için 90 saniyelik imzalı video URL'si üretir.

### İstek
`POST /functions/v1/get-playback-url`

Gövde:
```json
{ "episode_id": "UUID" }
```

Authorization başlığında kullanıcının Supabase access token'ı bulunmalıdır.

### Güvenlik
- İstemci doğrudan service role anahtarını görmez.
- Bölüm ve dizi yayın durumu sunucu tarafında doğrulanır.
- Medya yolu, beklenen yapımcı/dizi/bölüm klasörleriyle eşleşmelidir.
- İmzalı video URL'si 600 saniye (10 dakika) sonra sona erer.
- Özel bucket üzerinde anonim okuma açılmaz.
- CORS için `ALLOWED_ORIGINS` secret'ına izin verilen web origin'leri noktalı virgülle ayrılarak girilmelidir. Native mobil isteklerde Origin olmayabilir.

### Dağıtım öncesi
1. Private storage migration'ını Supabase'e uygula.
2. Edge Function secrets değerlerini Supabase dashboard'dan güvenli şekilde tanımla.
3. Function'ı deploy et ve yalnızca test kullanıcısıyla dene.
4. Geçersiz token, taslak bölüm, arşiv dizi, yanlış medya yolu ve süresi geçmiş URL testlerini yap.
5. CDN/HLS, reklam yerleşimi, VIP kontrolleri, hız sınırı ve izleme filigranı ayrıca tamamlanmalıdır.

Bu ilk sürüm yalnızca yayınlanmış bölümler için güvenli kısa ömürlü URL üretir; henüz video dönüştürme veya reklam/VIP gelir ölçümü yapmaz.
