-- VizoraMax Short: server-enforced episode access tiers
-- VIP status is trusted only when written by a verified payment webhook/server process.
alter table public.episodes
  add column if not exists access_tier text not null default 'free'
  check (access_tier in ('free', 'vip'));

create index if not exists idx_episodes_access_tier
  on public.episodes(access_tier, status);

comment on column public.episodes.access_tier is
  'Playback entitlement: free or vip. Enforced by the episode-playback-url Edge Function.';
