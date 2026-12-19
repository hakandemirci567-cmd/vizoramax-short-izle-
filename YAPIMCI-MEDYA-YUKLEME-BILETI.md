# VizoraMax Short — Yapımcı medya yükleme bileti

Edge Function: `supabase/functions/create-media-upload/index.ts`

Yapımcı önce kendi Supabase oturumuyla bu fonksiyona istek gönderir. Fonksiyon:
- Oturumu doğrular.
- Yapımcı hesabının aktif olduğunu kontrol eder.
- Bölüm/dizi sahipliğini ve taslak durumunu kontrol eder.
- Uzantı ve MIME türünün izin verilen formatlarla eşleşmesini denetler.
- Kendi ürettiği UUID içeren güvenli dosya yolu için imzalı yükleme bileti oluşturur.

## Video isteği
```json
{
  "media_kind": "video",
  "series_id": "SERIES_UUID",
  "episode_id": "EPISODE_UUID",
  "file_name": "bolum-01.mp4",
  "content_type": "video/mp4"
}
```

## Afiş isteği
```json
{
  "media_kind": "cover",
  "series_id": "SERIES_UUID",
  "file_name": "afis.webp",
  "content_type": "image/webp"
}
```

Yanıttaki `bucket`, `path` ve `token` değerleri istemcide Supabase Storage `uploadToSignedUrl(path, token, file)` çağrısında kullanılır. Yükleme tamamlanınca ilgili güvenli RPC ile dosya dizi/bölüm kaydına bağlanır.

Bilet yanıtı iki saatlik süre bilgisi taşır. Dosya boyutu Storage bucket limitleriyle sınırlandırılır. Büyük dosyalarda yeniden başlatılabilir yükleme (TUS), gerçek dosya/codec taraması ve kötü amaçlı içerik taraması ayrıca kurulmalıdır.
