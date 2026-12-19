# Yapımcı RPC girdi güvenliği düzeltmesi

Migration: `supabase/migrations/20261219_producer_rpc_input_hardening.sql`

- Slug doğrulaması daha sade ve PostgreSQL uyumlu desenle yapılır.
- Yeni dizi oluşturulurken istemcinin keyfî bir `cover_path` yazması engellenir.
- Dizi taslağı güncellenirken de cover path doğrudan değiştirilemez.
- Afiş yalnızca private Storage'a yüklendikten sonra `producer_set_series_cover_asset` RPC'siyle bağlanır.
- Var olan RPC imzaları korunmuştur; eski istemci parametre gönderse bile boş olmayan cover path reddedilir.

Bu migration, temel şema ve yapımcı portalı RPC migration'larından sonra; medya bağlama migration'ından önce veya sonra uygulanabilir.
