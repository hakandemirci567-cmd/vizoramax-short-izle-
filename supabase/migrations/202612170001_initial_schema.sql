-- VizoraMax Short - Supabase database foundation
-- Apply in a new Supabase project using the SQL Editor.
-- Keep all video files in private storage buckets. Never put provider secrets in the browser.

create extension if not exists pgcrypto;

create schema if not exists app_private;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.user_roles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null default 'viewer' check (role in ('viewer','admin')),
  created_at timestamptz not null default now()
);

create table if not exists public.series (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  title text not null,
  synopsis text not null default '',
  poster_path text,
  category text,
  status text not null default 'draft' check (status in ('draft','published','archived')),
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.episodes (
  id uuid primary key default gen_random_uuid(),
  series_id uuid not null references public.series(id) on delete cascade,
  episode_number integer not null check (episode_number > 0),
  title text not null,
  synopsis text not null default '',
  duration_seconds integer check (duration_seconds is null or duration_seconds > 0),
  video_object_path text,
  thumbnail_path text,
  status text not null default 'draft' check (status in ('draft','published','archived')),
  published_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(series_id, episode_number)
);

create table if not exists public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  plan text not null check (plan in ('vip_monthly','vip_yearly')),
  status text not null default 'pending' check (status in ('pending','active','past_due','cancelled','expired','refunded')),
  amount_try integer not null check (amount_try > 0),
  currency text not null default 'TRY' check (currency = 'TRY'),
  starts_at timestamptz,
  ends_at timestamptz,
  provider text,
  provider_customer_id text,
  provider_subscription_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at is null or starts_at is null or ends_at > starts_at)
);

create index if not exists subscriptions_user_status_idx
  on public.subscriptions(user_id, status, ends_at desc);

create table if not exists public.payment_events (
  id uuid primary key default gen_random_uuid(),
  provider text not null,
  provider_event_id text not null,
  event_type text not null,
  processed_at timestamptz,
  received_at timestamptz not null default now(),
  payload jsonb not null default '{}'::jsonb,
  unique(provider, provider_event_id)
);

create table if not exists public.ad_campaigns (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  media_url text not null,
  click_url text,
  active boolean not null default false,
  starts_at timestamptz,
  ends_at timestamptz,
  weight integer not null default 1 check (weight > 0),
  created_at timestamptz not null default now()
);

create table if not exists public.playback_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  episode_id uuid not null references public.episodes(id) on delete cascade,
  event_type text not null check (event_type in ('play','complete','ad_impression','ad_click')),
  created_at timestamptz not null default now()
);

create index if not exists playback_events_episode_created_idx
  on public.playback_events(episode_id, created_at desc);

create table if not exists public.watch_history (
  user_id uuid not null references auth.users(id) on delete cascade,
  episode_id uuid not null references public.episodes(id) on delete cascade,
  position_seconds integer not null default 0 check (position_seconds >= 0),
  updated_at timestamptz not null default now(),
  primary key(user_id, episode_id)
);

create table if not exists public.favorites (
  user_id uuid not null references auth.users(id) on delete cascade,
  series_id uuid not null references public.series(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(user_id, series_id)
);

create or replace function app_private.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.user_roles r
    where r.user_id = (select auth.uid()) and r.role = 'admin'
  );
$$;

revoke all on function app_private.is_admin() from public;
grant usage on schema app_private to anon, authenticated;
grant execute on function app_private.is_admin() to authenticated;

create or replace function app_private.has_active_vip()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.subscriptions s
    where s.user_id = (select auth.uid())
      and s.status = 'active'
      and s.starts_at <= now()
      and s.ends_at > now()
  );
$$;

revoke all on function app_private.has_active_vip() from public;
grant usage on schema app_private to anon, authenticated;
grant execute on function app_private.has_active_vip() to authenticated;

alter table public.profiles enable row level security;
alter table public.user_roles enable row level security;
alter table public.series enable row level security;
alter table public.episodes enable row level security;
alter table public.subscriptions enable row level security;
alter table public.payment_events enable row level security;
alter table public.ad_campaigns enable row level security;
alter table public.playback_events enable row level security;
alter table public.watch_history enable row level security;
alter table public.favorites enable row level security;

drop policy if exists "profile read own or admin" on public.profiles;
create policy "profile read own or admin" on public.profiles
for select to authenticated using (id = (select auth.uid()) or app_private.is_admin());

drop policy if exists "profile update own" on public.profiles;
create policy "profile update own" on public.profiles
for update to authenticated using (id = (select auth.uid()))
with check (id = (select auth.uid()));

drop policy if exists "roles admin read" on public.user_roles;
create policy "roles admin read" on public.user_roles
for select to authenticated using (app_private.is_admin());

drop policy if exists "published series visible" on public.series;
create policy "published series visible" on public.series
for select to anon, authenticated using (status = 'published' or app_private.is_admin());

drop policy if exists "admin manages series" on public.series;
create policy "admin manages series" on public.series
for all to authenticated using (app_private.is_admin()) with check (app_private.is_admin());

drop policy if exists "published episodes visible" on public.episodes;
create policy "published episodes visible" on public.episodes
for select to anon, authenticated using (
  (status = 'published' and exists (
    select 1 from public.series s where s.id = series_id and s.status = 'published'
  )) or app_private.is_admin()
);

drop policy if exists "admin manages episodes" on public.episodes;
create policy "admin manages episodes" on public.episodes
for all to authenticated using (app_private.is_admin()) with check (app_private.is_admin());

drop policy if exists "user reads own subscription" on public.subscriptions;
create policy "user reads own subscription" on public.subscriptions
for select to authenticated using (user_id = (select auth.uid()) or app_private.is_admin());

drop policy if exists "admin reads payment events" on public.payment_events;
create policy "admin reads payment events" on public.payment_events
for select to authenticated using (app_private.is_admin());

drop policy if exists "active ads readable" on public.ad_campaigns;
create policy "active ads readable" on public.ad_campaigns
for select to anon, authenticated using (
  active = true and (starts_at is null or starts_at <= now())
  and (ends_at is null or ends_at > now())
);

drop policy if exists "admin manages ads" on public.ad_campaigns;
create policy "admin manages ads" on public.ad_campaigns
for all to authenticated using (app_private.is_admin()) with check (app_private.is_admin());

drop policy if exists "user reads own playback events" on public.playback_events;
create policy "user reads own playback events" on public.playback_events
for select to authenticated using (user_id = (select auth.uid()) or app_private.is_admin());

drop policy if exists "user manages own watch history" on public.watch_history;
create policy "user manages own watch history" on public.watch_history
for all to authenticated using (user_id = (select auth.uid()))
with check (user_id = (select auth.uid()));

drop policy if exists "user manages own favorites" on public.favorites;
create policy "user manages own favorites" on public.favorites
for all to authenticated using (user_id = (select auth.uid()))
with check (user_id = (select auth.uid()));

-- No client-side INSERT/UPDATE/DELETE policies are intentionally provided for
-- subscriptions, payment_events, user_roles, or playback_events.
-- Trusted server functions/webhooks must own those writes.
-- Do not grant the browser access to service-role credentials.

-- Subscription plan prices (TRY): vip_monthly = 59900 kuruş; vip_yearly = 599000 kuruş.
-- Free accounts have no subscription row. Only a verified payment webhook may activate VIP.
