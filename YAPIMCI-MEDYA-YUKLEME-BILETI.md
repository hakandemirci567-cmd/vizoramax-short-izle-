# VizoraMax Short — İçerik üreticisi medya yükleme bileti

Edge Functions:
- `create-media-upload`: oturum, e-posta doğrulaması, etkin içerik üreticisi hesabı, dizi/bölüm sahipliği, taslak durumu, dosya türü, boyut ve yükleme kotasını kontrol eder; tek kullanımlık özel depolama bileti üretir.
- `complete-media-upload`: yükleme kaydını ve dosya metaverisini kontrol eder, dosyanın ilk baytlarındaki imzayı doğrular ve ancak başarılıysa medya yolunu dizi/bölüm taslağına bağlar.

## İstek gövdesi

Video:
```json
{
  "media_kind": "video",
  "series_id": "SERIES_UUID",
  "episode_id": "EPISODE_UUID",
  "file_name": "bolum-01.mp4",
  "content_type": "video/mp4",
  "file_size_bytes": 125000000
}
```

Afiş:
```json
{
  "media_kind": "cover",
  "series_id": "SERIES_UUID",
  "file_name": "afis.webp",
  "content_type": "image/webp",
  "file_size_bytes": 850000
}
```

## Yükleme yöntemi

- Afişler, bilette dönen `bucket`, `path` ve `token` değerleriyle Supabase Storage `uploadToSignedUrl(path, token, file)` üzerinden yüklenir.
- Videolar, doğrudan `<project-ref>.storage.supabase.co` uç noktasına TUS protokolüyle yüklenir. İmzalı bilet `x-signature` başlığıyla, oturum belirteci `authorization` başlığıyla iletilir. 6 MB parçalar, ağ tekrar denemeleri ve yükleme ilerlemesi kullanılır.
- Video dosyası için izin verilen üst sınır 512 MB; afiş için 10 MB'dır. Yükleme kotası sunucu tarafında saatlik ve günlük olarak kontrol edilir.
- Yükleme tamamlanınca `complete-media-upload` çağrılır. Başarılı doğrulama sonrasında video yolu bölüm taslağına, afiş yolu dizi taslağına bağlanır.
- Bölüm incelemeye yalnızca doğrulanmış video yolu mevcutsa gönderilebilir. İçerik üreticisi doğrudan yayın yapamaz.

## Güvenlik sınırları

İlk bayt imzası ve metaveri kontrolü antivirüs taraması, codec doğrulaması veya HLS dönüştürmesi değildir. Dosya imzası doğrulandıktan sonra da bölüm taslakta kalır. Yayın öncesinde kötü amaçlı içerik taraması, codec/çözünürlük kontrolü, dikey video uyumluluğu ve HLS üretimi ayrı medya işleme hattında tamamlanmalıdır.

Bu akışın ön yüzü `creator-studio.html` ve `creator-studio.js` dosyalarındadır. Edge Function'lar dağıtılmadıysa arayüz yükleme işlemini başarısız olarak bildirir; sahte başarı göstermez.
