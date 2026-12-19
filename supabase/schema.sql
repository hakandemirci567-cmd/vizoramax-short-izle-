-- VizoraMax Short - Supabase başlangıç veri şeması
-- Bu dosya yalnızca geliştirme başlangıcıdır. Canlıya almadan önce test ve güvenlik incelemesi gerekir.
-- Uygulama rolü istemci tarafından değiştirilemez; yönetici işlemleri güvenilir sunucu tarafında yapılmalıdır.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  avatar_path text,
  preferred_language text not null default 'tr',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.producer_profiles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete restrict,
  studio_name text not null,
  contact_email text,
  account_status text not null default 'pending'
    check (account_status in ('pending', 'active', 'suspended')),
  created_at timestamptz not null default now()
);

create table if not exists public.series (
  id uuid primary key default gen_random_uuid(),
  producer_id uuid references public.producer_profiles(id) on delete restrict,
  title text not null,
  slug text not null unique,
  synopsis text,
  category text not null default 'Dram'
    check (category in ('Aksiyon', 'Romantik', 'Fantastik', 'Dram', 'Tarihî', 'Gizem', 'İntikam')),
  cover_path text,
  content_type text not null default 'partner'
    check (content_type in ('original', 'partner', 'co_production')),
  original_language text not null default 'en',
  status text not null default 'draft'
    check (status in ('draft', 'review', 'published', 'archived')),
  published_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.episodes (
  id uuid primary key default gen_random_uuid(),
  series_id uuid not null references public.series(id) on delete cascade,
  episode_number integer not null check (episode_number > 0),
  title text not null,
  synopsis text,
  duration_seconds integer check (duration_seconds is null or duration_seconds > 0),
  video_asset_path text,
  subtitle_metadata jsonb not null default '{}'::jsonb,
  status text not null default 'draft'
    check (status in ('draft', 'review', 'published', 'archived')),
  published_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (series_id, episode_number)
);

create table if not exists public.favorites (
  user_id uuid not null references auth.users(id) on delete cascade,
  series_id uuid not null references public.series(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, series_id)
);

create table if not exists public.watch_progress (
  user_id uuid not null references auth.users(id) on delete cascade,
  episode_id uuid not null references public.episodes(id) on delete cascade,
  position_seconds integer not null default 0 check (position_seconds >= 0),
  completed boolean not null default false,
  updated_at timestamptz not null default now(),
  primary key (user_id, episode_id)
);

create table if not exists public.license_agreements (
  id uuid primary key default gen_random_uuid(),
  producer_id uuid not null references public.producer_profiles(id) on delete restrict,
  series_id uuid references public.series(id) on delete set null,
  agreement_status text not null default 'draft'
    check (agreement_status in ('draft', 'under_review', 'active', 'expired', 'terminated')),
  territory text,
  start_date date,
  end_date date,
  revenue_share_percent numeric(5,2) not null default 40.00
    check (revenue_share_percent between 0 and 100),
  platform_share_percent numeric(5,2)
    generated always as (100.00 - revenue_share_percent) stored,
  terms_document_path text,
  signed_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.vip_memberships (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete restrict,
  provider text not null,
  provider_subscription_id text unique,
  membership_status text not null
    check (membership_status in ('pending', 'active', 'past_due', 'cancelled', 'expired')),
  current_period_start timestamptz,
  current_period_end timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.ad_events (
  id uuid primary key default gen_random_uuid(),
  series_id uuid references public.series(id) on delete set null,
  episode_id uuid references public.episodes(id) on delete set null,
  user_id uuid references auth.users(id) on delete set null,
  ad_provider text not null,
  provider_event_id text,
  event_type text not null,
  gross_amount numeric(14,4) not null default 0,
  currency char(3) not null default 'TRY',
  occurred_at timestamptz not null,
  recorded_at timestamptz not null default now(),
  unique (ad_provider, provider_event_id)
);

create table if not exists public.producer_ledger (
  id uuid primary key default gen_random_uuid(),
  producer_id uuid not null references public.producer_profiles(id) on delete restrict,
  series_id uuid references public.series(id) on delete set null,
  entry_type text not null
    check (entry_type in ('ad_share', 'vip_pool_share', 'adjustment', 'payment')),
  period_start date,
  period_end date,
  amount numeric(14,2) not null,
  currency char(3) not null default 'TRY',
  entry_status text not null default 'calculated'
    check (entry_status in ('calculated', 'approved', 'paid', 'reversed')),
  reference_code text,
  created_at timestamptz not null default now()
);

create table if not exists public.audit_logs (
  id bigint generated always as identity primary key,
  actor_user_id uuid references auth.users(id) on delete set null,
  action text not null,
  entity_type text not null,
  entity_id text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists idx_series_status_published
  on public.series(status, published_at desc);
create index if not exists idx_episodes_series_status
  on public.episodes(series_id, status, episode_number);
create index if not exists idx_watch_progress_user_updated
  on public.watch_progress(user_id, updated_at desc);
create index if not exists idx_license_producer
  on public.license_agreements(producer_id, agreement_status);
create index if not exists idx_ledger_producer_period
  on public.producer_ledger(producer_id, period_start desc);
create index if not exists idx_ad_events_occurred
  on public.ad_events(occurred_at);

-- JWT içindeki app_metadata güvenilir sunucu tarafından yönetilmelidir.
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(auth.jwt() -> 'app_metadata' ->> 'role' = 'admin', false);
$$;

create or replace function public.owns_producer_profile(target_producer_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.producer_profiles p
    where p.id = target_producer_id
      and p.user_id = auth.uid()
      and p.account_status = 'active'
  );
$$;

create or replace function public.owns_series(target_series_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.series s
    join public.producer_profiles p on p.id = s.producer_id
    where s.id = target_series_id
      and p.user_id = auth.uid()
      and p.account_status = 'active'
  );
$$;

alter table public.profiles enable row level security;
alter table public.producer_profiles enable row level security;
alter table public.series enable row level security;
alter table public.episodes enable row level security;
alter table public.favorites enable row level security;
alter table public.watch_progress enable row level security;
alter table public.license_agreements enable row level security;
alter table public.vip_memberships enable row level security;
alter table public.ad_events enable row level security;
alter table public.producer_ledger enable row level security;
alter table public.audit_logs enable row level security;

-- Profil: kullanıcı yalnızca kendi profilini görür ve günceller.
create policy profiles_select_own on public.profiles
  for select to authenticated
  using (user_id = auth.uid() or public.is_admin());
create policy profiles_insert_own on public.profiles
  for insert to authenticated
  with check (user_id = auth.uid());
create policy profiles_update_own on public.profiles
  for update to authenticated
  using (user_id = auth.uid() or public.is_admin())
  with check (user_id = auth.uid() or public.is_admin());

-- Yapımcı hesapları yalnızca sahibi ve yönetici tarafından okunabilir.
-- Yapımcı hesabı açma/durum değiştirme güvenilir yönetici işlemiyle yapılmalıdır.
create policy producer_profiles_select_owner_admin on public.producer_profiles
  for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

-- Katalog: herkes yalnızca yayımlanmış dizileri görür; yapımcı kendi dizisini görebilir.
create policy series_read_published_or_owned on public.series
  for select to anon, authenticated
  using (
    status = 'published'
    or public.is_admin()
    or (producer_id is not null and public.owns_producer_profile(producer_id))
  );
create policy series_admin_manage on public.series
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- Bölümler: yayımlanmış bir dizinin yayımlanmış bölümü herkese açıktır.
create policy episodes_read_published_or_owned on public.episodes
  for select to anon, authenticated
  using (
    (
      status = 'published'
      and exists (
        select 1 from public.series s
        where s.id = episodes.series_id and s.status = 'published'
      )
    )
    or public.is_admin()
    or public.owns_series(series_id)
  );
create policy episodes_admin_manage on public.episodes
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- Yapımcı içerik yazma/yayımlama yetkisi bu ilk sürümde istemciye verilmez.
-- İçerik yükleme ve incelemeye gönderme sonraki aşamada sunucu tarafı kontrollü işlemle açılacaktır.

create policy favorites_manage_own on public.favorites
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy watch_progress_manage_own on public.watch_progress
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy license_agreements_read_owner_admin on public.license_agreements
  for select to authenticated
  using (public.is_admin() or public.owns_producer_profile(producer_id));
create policy license_agreements_admin_manage on public.license_agreements
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create policy vip_memberships_read_own on public.vip_memberships
  for select to authenticated
  using (user_id = auth.uid() or public.is_admin());
-- VIP kayıtlarını yalnızca ödeme sağlayıcısı webhook'u / güvenilir sunucu günceller.

create policy producer_ledger_read_owner_admin on public.producer_ledger
  for select to authenticated
  using (public.is_admin() or public.owns_producer_profile(producer_id));
-- Finansal kayıt ekleme/değiştirme yalnızca güvenilir sunucu rolüne aittir.

create policy audit_logs_read_admin on public.audit_logs
  for select to authenticated
  using (public.is_admin());
-- Denetim kayıtları istemci tarafından eklenemez veya değiştirilemez.
-- ad_events için istemci politikası yoktur; olaylar doğrulanmış sunucu/webhook üzerinden yazılır.

-- NOT: Supabase service_role RLS'yi aşabildiğinden anahtar asla tarayıcıya veya mobil uygulamaya konulmamalıdır.
