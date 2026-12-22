-- Adds optional Mux metadata while preserving existing Supabase Storage media.
-- Apply only after the project's migration history has been reconciled.
alter table public.episodes
  add column if not exists mux_asset_id text,
  add column if not exists mux_playback_id text;

comment on column public.episodes.mux_asset_id is
  'Mux Video asset ID for the processed episode; never expose as a playback credential.';
comment on column public.episodes.mux_playback_id is
  'Mux signed playback ID. JWTs are generated server-side by get-playback-url.';
